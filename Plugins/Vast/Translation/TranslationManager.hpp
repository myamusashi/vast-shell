#pragma once

#include <qcontainerfwd.h>
#include <qobject.h>
#include <qpointer.h>
#include <qtmetamacros.h>
#include <qqmlintegration.h>
#include <qtranslator.h>
#include <qstring.h>

class TranslationManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString currentLanguage READ currentLanguage WRITE setCurrentLanguage NOTIFY languageChanged)
    QML_ELEMENT
    QML_SINGLETON

  public:
    static constexpr auto DEFAULT_TRANSLATION_PATH = ":/translations";

    explicit TranslationManager(QObject* parent = nullptr);

    [[nodiscard]] QString                 currentLanguage() const;
    void                                  setCurrentLanguage(const QString& language);

    [[nodiscard]] Q_INVOKABLE bool        loadTranslation(const QString& language, const QString& translationPath = DEFAULT_TRANSLATION_PATH);
    [[nodiscard]] Q_INVOKABLE QStringList availableLanguages() const;

  Q_SIGNALS:
    void languageChanged();

  private:
    // Owned by this via Qt parent-child hierarchy.
    QPointer<QTranslator> mTranslator;
    QString               mCurrentLanguage;
    QString               mTranslationPath;
    const QStringList     M_AVAILABLE_LANGUAGES;
};
