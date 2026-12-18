#include "TranslationManager.hpp"

#include <qdebug.h>
#include <qobject.h>
#include <qlogging.h>
#include <qguiapplication.h>
#include <qtmetamacros.h>
#include <qqml.h>
#include <qqmlengine.h>
#include <qlocale.h>
#include <qstring.h>

TranslationManager::TranslationManager(QObject* parent) :
    QObject(parent), mTranslator(new QTranslator(this)), mCurrentLanguage(QStringLiteral("en_US")), mTranslationPath(QString::fromUtf8(DEFAULT_TRANSLATION_PATH)),
    // clang-format off
    M_AVAILABLE_LANGUAGES({
        QStringLiteral("en_US"), 
        QStringLiteral("id_ID")
    }) {} // clang-format on

QString TranslationManager::currentLanguage() const {
    return mCurrentLanguage;
}

void TranslationManager::setCurrentLanguage(const QString& language) {
    if (mCurrentLanguage == language)
        return;

    if (!loadTranslation(language, mTranslationPath))
        qWarning() << "Language switch failed, staying on:" << mCurrentLanguage;
}

bool TranslationManager::loadTranslation(const QString& language, const QString& translationPath) {
    const QString filePath = translationPath + QStringLiteral("/") + language + QStringLiteral(".qm");

    qDebug() << "Loading translation:" << filePath;

    auto* candidate = new QTranslator(this);
    if (!candidate->load(filePath)) {
        delete candidate;
        qWarning() << "Failed to load translation:" << filePath << "— keeping" << mCurrentLanguage;
        return false;
    }

    if (mTranslator) {
        QGuiApplication::removeTranslator(mTranslator);
        delete mTranslator;
    }
    mTranslator = candidate;
    QGuiApplication::installTranslator(mTranslator);

    mTranslationPath = translationPath;
    mCurrentLanguage = language;
    QLocale::setDefault(QLocale(language));
    Q_EMIT languageChanged();

    auto* engine = qmlEngine(this);
    if (engine)
        engine->retranslate();

    qDebug() << "Translation loaded successfully:" << language;
    return true;
}

QStringList TranslationManager::availableLanguages() const {
    return M_AVAILABLE_LANGUAGES;
}
