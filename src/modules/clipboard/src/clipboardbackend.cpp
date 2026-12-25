#include "clipboardbackend.h"
#include "ext-data-control-v1-client-protocol.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QUuid>

#include <algorithm>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>
#include <wayland-client.h>

namespace {

void registryGlobal(void *data, wl_registry *reg, uint32_t name, const char *iface, uint32_t version) {
    static_cast<ClipboardWorker *>(data)->handleGlobal(reg, name, iface, version);
}

void registryGlobalRemove(void *, wl_registry *, uint32_t) {}

const wl_registry_listener kRegistryListener = {
    .global = registryGlobal,
    .global_remove = registryGlobalRemove,
};

void offerMime(void *data, ext_data_control_offer_v1 *offer, const char *mime) {
    static_cast<ClipboardWorker *>(data)->handleOfferMime(offer, mime);
}

const ext_data_control_offer_v1_listener kOfferListener = {
    .offer = offerMime,
};

void deviceDataOffer(void *data, ext_data_control_device_v1 *, ext_data_control_offer_v1 *offer) {
    static_cast<ClipboardWorker *>(data)->handleDataOffer(offer);
}

void deviceSelection(void *data, ext_data_control_device_v1 *, ext_data_control_offer_v1 *offer) {
    static_cast<ClipboardWorker *>(data)->handleSelection(offer);
}

void deviceFinished(void *, ext_data_control_device_v1 *) {}

void devicePrimarySelection(void *data, ext_data_control_device_v1 *, ext_data_control_offer_v1 *offer) {
    static_cast<ClipboardWorker *>(data)->handlePrimarySelection(offer);
}

const ext_data_control_device_v1_listener kDeviceListener = {
    .data_offer = deviceDataOffer,
    .selection = deviceSelection,
    .finished = deviceFinished,
    .primary_selection = devicePrimarySelection,
};

void sourceSend(void *data, ext_data_control_source_v1 *source, const char *mime, int32_t fd) {
    static_cast<ClipboardWorker *>(data)->handleSourceSend(source, mime, fd);
}

void sourceCancelled(void *data, ext_data_control_source_v1 *source) {
    static_cast<ClipboardWorker *>(data)->handleSourceCancelled(source);
}

const ext_data_control_source_v1_listener kSourceListener = {
    .send = sourceSend,
    .cancelled = sourceCancelled,
};

bool hasPasswordHint(const QStringList &mimes) {
    for (const QString &m : mimes) {
        if (m.contains(QStringLiteral("passwordmanagerhint"), Qt::CaseInsensitive))
            return true;
    }
    return false;
}

QByteArray sha256Of(const QByteArray &data) {
    return QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex();
}

}

ClipboardWorker::ClipboardWorker(QObject *parent) : QThread(parent) {
    if (pipe2(m_wakePipe, O_NONBLOCK | O_CLOEXEC) != 0) {
        m_wakePipe[0] = -1;
        m_wakePipe[1] = -1;
    }
}

ClipboardWorker::~ClipboardWorker() {
    stop();
    if (m_wakePipe[0] >= 0) close(m_wakePipe[0]);
    if (m_wakePipe[1] >= 0) close(m_wakePipe[1]);
}

void ClipboardWorker::stop() {
    m_stop.store(true);
    if (m_wakePipe[1] >= 0) {
        char b = 1;
        ssize_t ignored = write(m_wakePipe[1], &b, 1);
        (void)ignored;
    }
    if (isRunning()) wait(2000);
}

void ClipboardWorker::enqueueSelection(const OutgoingSelection &sel) {
    {
        QMutexLocker lock(&m_mutex);
        m_pending.push_back(sel);
    }
    if (m_wakePipe[1] >= 0) {
        char b = 1;
        ssize_t ignored = write(m_wakePipe[1], &b, 1);
        (void)ignored;
    }
}

void ClipboardWorker::handleGlobal(wl_registry *reg, uint32_t name, const char *iface, uint32_t version) {
    if (std::strcmp(iface, wl_seat_interface.name) == 0 && !m_seat) {
        m_seat = static_cast<wl_seat *>(wl_registry_bind(reg, name, &wl_seat_interface, std::min(version, 1u)));
    } else if (std::strcmp(iface, ext_data_control_manager_v1_interface.name) == 0 && !m_manager) {
        m_manager = static_cast<ext_data_control_manager_v1 *>(
            wl_registry_bind(reg, name, &ext_data_control_manager_v1_interface, 1));
    }
}

void ClipboardWorker::handleDataOffer(ext_data_control_offer_v1 *offer) {
    if (!offer) return;
    auto entry = std::make_unique<OfferData>();
    entry->offer = offer;
    m_offers.push_back(std::move(entry));
    ext_data_control_offer_v1_add_listener(offer, &kOfferListener, this);
}

void ClipboardWorker::handleOfferMime(ext_data_control_offer_v1 *offer, const char *mime) {
    if (!offer || !mime) return;
    for (auto &o : m_offers) {
        if (o->offer == offer) {
            o->mimes.append(QString::fromUtf8(mime));
            return;
        }
    }
}

void ClipboardWorker::handlePrimarySelection(ext_data_control_offer_v1 *offer) {
    if (!offer) return;
    for (auto it = m_offers.begin(); it != m_offers.end(); ++it) {
        if ((*it)->offer == offer) {
            ext_data_control_offer_v1_destroy(offer);
            m_offers.erase(it);
            return;
        }
    }
    ext_data_control_offer_v1_destroy(offer);
}

QByteArray ClipboardWorker::receiveFromOffer(ext_data_control_offer_v1 *offer, const QString &mime) {
    int fds[2];
    if (pipe2(fds, O_CLOEXEC) != 0) return {};

    QByteArray mimeBytes = mime.toUtf8();
    ext_data_control_offer_v1_receive(offer, mimeBytes.constData(), fds[1]);
    close(fds[1]);
    wl_display_flush(m_display);

    int flags = fcntl(fds[0], F_GETFL, 0);
    if (flags >= 0) fcntl(fds[0], F_SETFL, flags | O_NONBLOCK);

    QByteArray out;
    char buf[8192];
    qint64 deadline = QDateTime::currentMSecsSinceEpoch() + 1500;
    while (!m_stop.load()) {
        qint64 remain = deadline - QDateTime::currentMSecsSinceEpoch();
        if (remain <= 0) break;
        pollfd pfd{fds[0], POLLIN, 0};
        int rc = poll(&pfd, 1, static_cast<int>(remain));
        if (rc <= 0) break;
        ssize_t n = read(fds[0], buf, sizeof(buf));
        if (n > 0) {
            out.append(buf, static_cast<qsizetype>(n));
            if (out.size() > 16 * 1024 * 1024) {
                out.clear();
                break;
            }
        } else if (n == 0) {
            break;
        } else {
            break;
        }
    }
    close(fds[0]);
    return out;
}

void ClipboardWorker::handleSelection(ext_data_control_offer_v1 *offer) {
    if (!offer) return;

    QStringList mimes;
    for (auto it = m_offers.begin(); it != m_offers.end(); ++it) {
        if ((*it)->offer == offer) {
            mimes = (*it)->mimes;
            m_offers.erase(it);
            break;
        }
    }

    if (hasPasswordHint(mimes)) {
        ext_data_control_offer_v1_destroy(offer);
        return;
    }

    QString chosenKind;
    QString chosenMime;
    const QStringList imageMimes = {
        QStringLiteral("image/png"),
        QStringLiteral("image/jpeg"),
        QStringLiteral("image/webp"),
    };
    const QStringList textMimes = {
        QStringLiteral("text/plain;charset=utf-8"),
        QStringLiteral("text/plain"),
        QStringLiteral("UTF8_STRING"),
    };

    for (const QString &m : imageMimes) {
        if (mimes.contains(m)) {
            chosenKind = QStringLiteral("image");
            chosenMime = m;
            break;
        }
    }
    if (chosenMime.isEmpty()) {
        for (const QString &m : textMimes) {
            if (mimes.contains(m)) {
                chosenKind = QStringLiteral("text");
                chosenMime = m;
                break;
            }
        }
    }

    QByteArray payload;
    if (!chosenMime.isEmpty()) payload = receiveFromOffer(offer, chosenMime);
    ext_data_control_offer_v1_destroy(offer);

    if (payload.isEmpty()) return;
    QByteArray h = sha256Of(payload);
    if (!m_lastSentHash.isEmpty() && h == m_lastSentHash) {
        m_lastSentHash.clear();
        return;
    }
    emit selectionCaptured(chosenKind, chosenMime, payload);
}

void ClipboardWorker::handleSourceSend(ext_data_control_source_v1 *source, const char *, int32_t fd) {
    if (source == m_activeSource && !m_activeData.isEmpty()) {
        const char *ptr = m_activeData.constData();
        qsizetype left = m_activeData.size();
        while (left > 0) {
            ssize_t written = write(fd, ptr, static_cast<size_t>(left));
            if (written <= 0) break;
            ptr += written;
            left -= written;
        }
    }
    close(fd);
}

void ClipboardWorker::handleSourceCancelled(ext_data_control_source_v1 *source) {
    if (source == m_activeSource) {
        m_activeSource = nullptr;
        m_activeData.clear();
    }
    if (source) ext_data_control_source_v1_destroy(source);
}

void ClipboardWorker::applyPendingSelections() {
    std::vector<OutgoingSelection> batch;
    {
        QMutexLocker lock(&m_mutex);
        batch.swap(m_pending);
    }
    if (!m_manager || !m_device) return;
    for (const auto &sel : batch) {
        if (m_activeSource) {
            ext_data_control_source_v1_destroy(m_activeSource);
            m_activeSource = nullptr;
        }
        m_activeData.clear();
        if (sel.clearOnly) {
            m_lastSentHash.clear();
            ext_data_control_device_v1_set_selection(m_device, nullptr);
            continue;
        }
        m_activeSource = ext_data_control_manager_v1_create_data_source(m_manager);
        if (!m_activeSource) continue;
        ext_data_control_source_v1_add_listener(m_activeSource, &kSourceListener, this);
        for (const QString &m : sel.mimes) {
            QByteArray mb = m.toUtf8();
            ext_data_control_source_v1_offer(m_activeSource, mb.constData());
        }
        m_activeData = sel.data;
        m_lastSentHash = sha256Of(sel.data);
        ext_data_control_device_v1_set_selection(m_device, m_activeSource);
    }
    wl_display_flush(m_display);
}

void ClipboardWorker::run() {
    m_display = wl_display_connect(nullptr);
    if (!m_display) {
        emit availabilityChanged(false);
        return;
    }

    m_registry = wl_display_get_registry(m_display);
    wl_registry_add_listener(m_registry, &kRegistryListener, this);
    wl_display_roundtrip(m_display);

    if (!m_manager || !m_seat) {
        emit availabilityChanged(false);
        if (m_manager) ext_data_control_manager_v1_destroy(m_manager);
        if (m_seat) wl_seat_destroy(m_seat);
        wl_registry_destroy(m_registry);
        wl_display_disconnect(m_display);
        m_display = nullptr;
        return;
    }

    m_device = ext_data_control_manager_v1_get_data_device(m_manager, m_seat);
    ext_data_control_device_v1_add_listener(m_device, &kDeviceListener, this);
    wl_display_flush(m_display);
    emit availabilityChanged(true);

    int wlFd = wl_display_get_fd(m_display);
    while (!m_stop.load()) {
        while (wl_display_prepare_read(m_display) != 0) {
            if (wl_display_dispatch_pending(m_display) < 0) {
                m_stop.store(true);
                break;
            }
        }
        if (m_stop.load()) {
            wl_display_cancel_read(m_display);
            break;
        }
        wl_display_flush(m_display);

        pollfd fds[2];
        fds[0] = {wlFd, POLLIN, 0};
        fds[1] = {m_wakePipe[0], POLLIN, 0};
        int rc = poll(fds, m_wakePipe[0] >= 0 ? 2 : 1, 500);
        if (rc < 0) {
            wl_display_cancel_read(m_display);
            break;
        }
        if (fds[0].revents & POLLIN) {
            if (wl_display_read_events(m_display) < 0) break;
            if (wl_display_dispatch_pending(m_display) < 0) break;
        } else {
            wl_display_cancel_read(m_display);
        }
        if (m_wakePipe[0] >= 0 && (fds[1].revents & POLLIN)) {
            char drain[64];
            while (read(m_wakePipe[0], drain, sizeof(drain)) > 0) {}
            applyPendingSelections();
        }
        if (fds[0].revents & (POLLERR | POLLHUP)) break;
    }

    for (auto &o : m_offers) {
        if (o->offer) ext_data_control_offer_v1_destroy(o->offer);
    }
    m_offers.clear();
    if (m_activeSource) ext_data_control_source_v1_destroy(m_activeSource);
    if (m_device) ext_data_control_device_v1_destroy(m_device);
    if (m_manager) ext_data_control_manager_v1_destroy(m_manager);
    if (m_seat) wl_seat_destroy(m_seat);
    if (m_registry) wl_registry_destroy(m_registry);
    wl_display_disconnect(m_display);
    m_display = nullptr;
}

ClipboardBackend::ClipboardBackend(QObject *parent) : QObject(parent) {
    loadHistory();
    m_worker = new ClipboardWorker(this);
    connect(m_worker, &ClipboardWorker::availabilityChanged, this, &ClipboardBackend::onAvailabilityChanged, Qt::QueuedConnection);
    connect(m_worker, &ClipboardWorker::selectionCaptured, this, &ClipboardBackend::onSelectionCaptured, Qt::QueuedConnection);
    m_worker->start();
}

ClipboardBackend::~ClipboardBackend() {
    if (m_worker) m_worker->stop();
}

QString ClipboardBackend::cacheDir() const {
    QString base = qEnvironmentVariable("XDG_CACHE_HOME");
    if (base.isEmpty()) base = QDir::homePath() + QStringLiteral("/.cache");
    QString dir = base + QStringLiteral("/lickintosh/clipboard");
    QDir().mkpath(dir);
    return dir;
}

QString ClipboardBackend::historyPath() const {
    QString base = qEnvironmentVariable("XDG_STATE_HOME");
    if (base.isEmpty()) base = QDir::homePath() + QStringLiteral("/.local/state");
    QString dir = base + QStringLiteral("/lickintosh");
    QDir().mkpath(dir);
    return dir + QStringLiteral("/clipboard-history.json");
}

QVariantList ClipboardBackend::items() const {
    QVariantList out;
    out.reserve(static_cast<qsizetype>(m_entries.size()));
    for (const auto &e : m_entries) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), e.id);
        m.insert(QStringLiteral("kind"), e.kind);
        m.insert(QStringLiteral("text"), e.text);
        m.insert(QStringLiteral("preview"), e.text.left(180).simplified());
        m.insert(QStringLiteral("mime"), e.mime);
        m.insert(QStringLiteral("imagePath"), e.imagePath);
        m.insert(QStringLiteral("pinned"), e.pinned);
        m.insert(QStringLiteral("timestamp"), e.timestamp);
        out.append(m);
    }
    return out;
}

void ClipboardBackend::onAvailabilityChanged(bool ok) {
    if (m_available == ok) return;
    m_available = ok;
    emit availableChanged();
}

void ClipboardBackend::onSelectionCaptured(const QString &kind, const QString &mime, const QByteArray &data) {
    addEntry(kind, mime, data);
}

void ClipboardBackend::addEntry(const QString &kind, const QString &mime, const QByteArray &data) {
    if (data.isEmpty() || data.size() > kMaxPayloadBytes) return;

    QByteArray h = sha256Of(data);
    for (size_t i = 0; i < m_entries.size(); ++i) {
        if (m_entries[i].hash == h && m_entries[i].kind == kind) {
            ClipboardEntry existing = m_entries[i];
            existing.timestamp = QDateTime::currentMSecsSinceEpoch();
            m_entries.erase(m_entries.begin() + static_cast<ptrdiff_t>(i));
            m_entries.insert(m_entries.begin(), existing);
            saveHistory();
            emit itemsChanged();
            return;
        }
    }

    ClipboardEntry entry;
    entry.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
    entry.kind = kind;
    entry.mime = mime;
    entry.hash = h;
    entry.timestamp = QDateTime::currentMSecsSinceEpoch();

    if (kind == QStringLiteral("text")) {
        QString txt = QString::fromUtf8(data);
        if (txt.trimmed().isEmpty()) return;
        entry.text = txt;
    } else if (kind == QStringLiteral("image")) {
        QString imgPath = cacheDir() + QStringLiteral("/") + QString::fromLatin1(h.left(24)) + QStringLiteral(".png");
        if (mime == QStringLiteral("image/png")) {
            QFile f(imgPath);
            if (!f.open(QIODevice::WriteOnly)) return;
            f.write(data);
            f.close();
        } else {
            QImage img;
            if (!img.loadFromData(data)) return;
            if (!img.save(imgPath, "PNG")) return;
        }
        entry.mime = QStringLiteral("image/png");
        entry.imagePath = imgPath;
    } else {
        return;
    }

    m_entries.insert(m_entries.begin(), entry);
    trimHistory();
    saveHistory();
    emit itemsChanged();
}

void ClipboardBackend::trimHistory() {
    int unpinned = 0;
    for (size_t i = 0; i < m_entries.size();) {
        if (m_entries[i].pinned) {
            ++i;
            continue;
        }
        ++unpinned;
        if (unpinned > kMaxUnpinned) {
            if (!m_entries[i].imagePath.isEmpty()) QFile::remove(m_entries[i].imagePath);
            m_entries.erase(m_entries.begin() + static_cast<ptrdiff_t>(i));
        } else {
            ++i;
        }
    }
}

void ClipboardBackend::copyText(const QString &text) {
    if (text.isEmpty()) return;
    QByteArray bytes = text.toUtf8();
    OutgoingSelection sel;
    sel.mimes = {QStringLiteral("text/plain;charset=utf-8"), QStringLiteral("text/plain"), QStringLiteral("UTF8_STRING")};
    sel.data = bytes;
    if (m_worker) m_worker->enqueueSelection(sel);
    addEntry(QStringLiteral("text"), QStringLiteral("text/plain;charset=utf-8"), bytes);
}

bool ClipboardBackend::copyImageFile(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return false;
    QByteArray bytes = f.readAll();
    f.close();
    if (bytes.isEmpty() || bytes.size() > kMaxPayloadBytes) return false;
    OutgoingSelection sel;
    sel.mimes = {QStringLiteral("image/png")};
    sel.data = bytes;
    if (m_worker) m_worker->enqueueSelection(sel);
    addEntry(QStringLiteral("image"), QStringLiteral("image/png"), bytes);
    return true;
}

void ClipboardBackend::selectItem(const QString &id) {
    for (const auto &e : m_entries) {
        if (e.id != id) continue;
        if (e.kind == QStringLiteral("text")) {
            copyText(e.text);
        } else if (e.kind == QStringLiteral("image") && !e.imagePath.isEmpty()) {
            copyImageFile(e.imagePath);
        }
        return;
    }
}

void ClipboardBackend::togglePin(const QString &id) {
    for (auto &e : m_entries) {
        if (e.id == id) {
            e.pinned = !e.pinned;
            saveHistory();
            emit itemsChanged();
            return;
        }
    }
}

void ClipboardBackend::removeItem(const QString &id) {
    for (size_t i = 0; i < m_entries.size(); ++i) {
        if (m_entries[i].id == id) {
            if (!m_entries[i].imagePath.isEmpty()) QFile::remove(m_entries[i].imagePath);
            m_entries.erase(m_entries.begin() + static_cast<ptrdiff_t>(i));
            saveHistory();
            emit itemsChanged();
            return;
        }
    }
}

void ClipboardBackend::clearUnpinned() {
    for (size_t i = 0; i < m_entries.size();) {
        if (!m_entries[i].pinned) {
            if (!m_entries[i].imagePath.isEmpty()) QFile::remove(m_entries[i].imagePath);
            m_entries.erase(m_entries.begin() + static_cast<ptrdiff_t>(i));
        } else {
            ++i;
        }
    }
    saveHistory();
    emit itemsChanged();
}

void ClipboardBackend::clearAll() {
    for (const auto &e : m_entries) {
        if (!e.imagePath.isEmpty()) QFile::remove(e.imagePath);
    }
    m_entries.clear();
    if (m_worker) {
        OutgoingSelection sel;
        sel.clearOnly = true;
        m_worker->enqueueSelection(sel);
    }
    saveHistory();
    emit itemsChanged();
}

void ClipboardBackend::loadHistory() {
    QFile f(historyPath());
    if (!f.open(QIODevice::ReadOnly)) return;
    QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    f.close();
    if (!doc.isArray()) return;
    for (const QJsonValue &v : doc.array()) {
        if (!v.isObject()) continue;
        QJsonObject o = v.toObject();
        ClipboardEntry e;
        e.id = o.value(QStringLiteral("id")).toString();
        e.kind = o.value(QStringLiteral("kind")).toString();
        e.text = o.value(QStringLiteral("text")).toString();
        e.mime = o.value(QStringLiteral("mime")).toString();
        e.imagePath = o.value(QStringLiteral("imagePath")).toString();
        e.hash = o.value(QStringLiteral("hash")).toString().toLatin1();
        e.pinned = o.value(QStringLiteral("pinned")).toBool();
        e.timestamp = static_cast<qint64>(o.value(QStringLiteral("timestamp")).toDouble());
        if (e.id.isEmpty()) continue;
        if (e.kind == QStringLiteral("image") && !QFileInfo::exists(e.imagePath)) continue;
        m_entries.push_back(e);
    }
}

void ClipboardBackend::saveHistory() {
    QJsonArray arr;
    for (const auto &e : m_entries) {
        QJsonObject o;
        o.insert(QStringLiteral("id"), e.id);
        o.insert(QStringLiteral("kind"), e.kind);
        o.insert(QStringLiteral("text"), e.text);
        o.insert(QStringLiteral("mime"), e.mime);
        o.insert(QStringLiteral("imagePath"), e.imagePath);
        o.insert(QStringLiteral("hash"), QString::fromLatin1(e.hash));
        o.insert(QStringLiteral("pinned"), e.pinned);
        o.insert(QStringLiteral("timestamp"), static_cast<double>(e.timestamp));
        arr.append(o);
    }
    QFile f(historyPath());
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) return;
    f.write(QJsonDocument(arr).toJson(QJsonDocument::Compact));
    f.close();
}
