#pragma once

#include <functional>
#include <optional>
#include <sys/types.h>

#include <qbytearray.h>
#include <qbytearrayview.h>
#include <qstring.h>

#include "PinentryProtocol.hpp"

namespace vast::pinentry {

    class IAssuanPromptBackend {
      public:
        using QualityCallback = std::function<std::optional<int>(QByteArrayView pinUtf8)>;
        using GenPinCallback  = std::function<std::optional<QByteArray>()>;

        IAssuanPromptBackend()                                       = default;
        virtual ~IAssuanPromptBackend()                              = default;
        IAssuanPromptBackend(const IAssuanPromptBackend&)            = delete;
        IAssuanPromptBackend& operator=(const IAssuanPromptBackend&) = delete;
        IAssuanPromptBackend(IAssuanPromptBackend&&)                 = delete;
        IAssuanPromptBackend&   operator=(IAssuanPromptBackend&&)    = delete;

        virtual SPinentryResult runPrompt(const SPinentryRequest& request, const QualityCallback& onQualityQuery, const GenPinCallback& onGenPinQuery) = 0;
    };

    class CAssuanSession {
      public:
        using WriteLineFn = std::function<void(QByteArrayView line)>;
        using ReadLineFn  = std::function<std::optional<QByteArray>()>;

        CAssuanSession(IAssuanPromptBackend& backend, WriteLineFn writeLine, ReadLineFn readLine, pid_t processId = 0);

        void run();
        bool processLine(QByteArrayView rawLine);

      private:
        void                         resetPromptState();
        void                         sendOk(QByteArrayView message = {});
        void                         sendError(int code, QByteArrayView message);
        void                         sendData(QByteArrayView data);
        void                         sendStatus(QByteArrayView keyword, QByteArrayView rest = {});

        void                         handleOption(QByteArrayView args);
        void                         handleGetInfo(QByteArrayView args);
        void                         handleGetPin();
        void                         handleConfirm(bool oneButton);
        void                         handleMessage();

        std::optional<int>           inquireQuality(QByteArrayView pinUtf8);
        std::optional<QByteArray>    inquireGenPin();
        std::optional<QByteArray>    readInquireData();

        [[nodiscard]] static QString decodeTextArg(QByteArrayView arg);
        [[nodiscard]] static QString decodeLabelArg(QByteArrayView arg);
        [[nodiscard]] QString        nextRequestId();

        IAssuanPromptBackend&        mBackend;
        WriteLineFn                  mWriteLine;
        ReadLineFn                   mReadLine;
        pid_t                        mProcessId      = 0;
        quint64                      mRequestCounter = 0;

        // Session-level options (survive RESET).
        QString mTtyName;
        QString mTtyType;
        QString mLcCtype;
        QString mLcMessages;
        QString mDefaultOk;
        QString mDefaultCancel;
        QString mDefaultNotOk;
        QString mDefaultPrompt;
        QString mDefaultError;
        bool    mAllowExternalPasswordCache = false;
        int     mDefaultTimeoutSeconds      = 0;

        // Per-prompt state (cleared by RESET; mError cleared after one prompt).
        QString mTitle;
        QString mDescription;
        QString mPrompt;
        QString mError;
        QString mOkLabel;
        QString mCancelLabel;
        QString mNotOkLabel;
        QString mRepeatPrompt;
        QString mRepeatError;
        bool    mQualityBar = false;
        QString mQualityTooltip;
        QString mGenPinLabel;
        QString mGenPinTooltip;
        int     mTimeoutSeconds = 0;
        QString mKeyInfo;
    };

} // namespace vast::pinentry
