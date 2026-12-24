#include <qabstractitemmodeltester.h>
#include <qobject.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qtest.h>
#include <qvariant.h>

#include <memory>

#include "../../Notifications/NotificationStackModel.hpp"

class TestNotificationStackModel : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void stacksNotificationsAndOrdersNewestFirst();
    void bumpsExistingGroupToTopWithoutRecreating();
    void updatesAndMigratesBetweenGroups();
    void removesItemsAndCollapsesEmptyGroups();
    void prunesDestroyedObjectsAutomatically();
    void expandToggleAndCollapseAll();
};

void TestNotificationStackModel::stacksNotificationsAndOrdersNewestFirst() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    QObject                      item1;
    QObject                      item2;
    QObject                      item3;

    model.upsertNotification(&item1, QStringLiteral("u1"), QStringLiteral("telegram::group::dev"), QStringLiteral("Telegram"), QStringLiteral("telegram"),
                             QStringLiteral("Dev Group"), true, 1, 1000);
    model.upsertNotification(&item2, QStringLiteral("u2"), QStringLiteral("steam"), QStringLiteral("Steam"), QStringLiteral("steam"), QString(), false, 1, 2000);
    model.upsertNotification(&item3, QStringLiteral("u3"), QStringLiteral("telegram::group::dev"), QStringLiteral("Telegram"), QStringLiteral("telegram"),
                             QStringLiteral("Dev Group"), true, 2, 3000);

    QCOMPARE(model.rowCount(), 2);
    QCOMPARE(model.totalNotificationCount(), 3);

    // Row 0 should now be telegram::group::dev (ts=3000) with 2 items and max urgency=2.
    const QModelIndex row0 = model.index(0, 0);
    QCOMPARE(model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::GroupKeyRole)).toString(), QStringLiteral("telegram::group::dev"));
    QCOMPARE(model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::CountRole)).toInt(), 2);
    QCOMPARE(model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::UrgencyRole)).toInt(), 2);
    QCOMPARE(model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::RevisionRole)).toInt(), 2);
    QCOMPARE(model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::LatestNotificationRole)).value<QObject*>(), &item3);

    const QVariantList items = model.data(row0, static_cast<int>(vast::NotificationStackModel::Roles::ItemsRole)).toList();
    QCOMPARE(items.size(), 2);
    QCOMPARE(items.at(0).value<QObject*>(), &item3);
    QCOMPARE(items.at(1).value<QObject*>(), &item1);
}

void TestNotificationStackModel::bumpsExistingGroupToTopWithoutRecreating() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    QObject                      a1;
    QObject                      b1;
    QObject                      a2;

    model.upsertNotification(&a1, QStringLiteral("a1"), QStringLiteral("groupA"), QStringLiteral("AppA"), QString(), QString(), false, 1, 100);
    model.upsertNotification(&b1, QStringLiteral("b1"), QStringLiteral("groupB"), QStringLiteral("AppB"), QString(), QString(), false, 1, 200);

    // Expand groupA before bumping it; expanded state must survive the move!
    model.setExpanded(QStringLiteral("groupA"), true);

    QSignalSpy movedSpy(&model, &QAbstractItemModel::rowsMoved);
    QSignalSpy insertedSpy(&model, &QAbstractItemModel::rowsInserted);

    model.upsertNotification(&a2, QStringLiteral("a2"), QStringLiteral("groupA"), QStringLiteral("AppA"), QString(), QString(), false, 1, 300);

    QCOMPARE(insertedSpy.count(), 0);
    QCOMPARE(movedSpy.count(), 1);
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::GroupKeyRole)).toString(), QStringLiteral("groupA"));
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), true);
}

void TestNotificationStackModel::updatesAndMigratesBetweenGroups() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    QObject                      item;
    model.upsertNotification(&item, QStringLiteral("u1"), QStringLiteral("group1"), QStringLiteral("App"), QString(), QStringLiteral("Title1"), true, 1, 100);
    QCOMPARE(model.rowCount(), 1);

    model.upsertNotification(&item, QStringLiteral("u1"), QStringLiteral("group2"), QStringLiteral("App"), QString(), QStringLiteral("Title2"), true, 2, 200);
    QCOMPARE(model.rowCount(), 1);
    QCOMPARE(model.totalNotificationCount(), 1);
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::GroupKeyRole)).toString(), QStringLiteral("group2"));
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::UrgencyRole)).toInt(), 2);
}

void TestNotificationStackModel::removesItemsAndCollapsesEmptyGroups() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    QObject                      a1;
    QObject                      a2;

    model.upsertNotification(&a1, QStringLiteral("a1"), QStringLiteral("groupA"), QStringLiteral("AppA"), QString(), QString(), false, 1, 100);
    model.upsertNotification(&a2, QStringLiteral("a2"), QStringLiteral("groupA"), QStringLiteral("AppA"), QString(), QString(), false, 2, 200);
    model.setExpanded(QStringLiteral("groupA"), true);

    model.removeNotification(QStringLiteral("a2"));
    QCOMPARE(model.rowCount(), 1);
    QCOMPARE(model.totalNotificationCount(), 1);
    // Dropping back to 1 item auto-collapses the stack.
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), false);
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::UrgencyRole)).toInt(), 1);

    model.removeNotification(QStringLiteral("a1"));
    QCOMPARE(model.rowCount(), 0);
    QCOMPARE(model.totalNotificationCount(), 0);
}

void TestNotificationStackModel::prunesDestroyedObjectsAutomatically() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    auto                         ephemeral = std::make_unique<QObject>();
    model.upsertNotification(ephemeral.get(), QStringLiteral("eph"), QStringLiteral("groupE"), QStringLiteral("App"), QString(), QString(), false, 1, 100);
    QCOMPARE(model.rowCount(), 1);

    ephemeral.reset();
    QCOMPARE(model.rowCount(), 0);
    QCOMPARE(model.totalNotificationCount(), 0);
}

void TestNotificationStackModel::expandToggleAndCollapseAll() {
    vast::NotificationStackModel model;
    QAbstractItemModelTester     tester(&model, QAbstractItemModelTester::FailureReportingMode::Fatal);

    QObject                      a1;
    QObject                      a2;
    QObject                      b1;
    QObject                      b2;

    model.upsertNotification(&a1, QStringLiteral("a1"), QStringLiteral("gA"), QStringLiteral("A"), QString(), QString(), false, 1, 100);
    model.upsertNotification(&a2, QStringLiteral("a2"), QStringLiteral("gA"), QStringLiteral("A"), QString(), QString(), false, 1, 150);
    model.upsertNotification(&b1, QStringLiteral("b1"), QStringLiteral("gB"), QStringLiteral("B"), QString(), QString(), false, 1, 200);
    model.upsertNotification(&b2, QStringLiteral("b2"), QStringLiteral("gB"), QStringLiteral("B"), QString(), QString(), false, 1, 250);

    model.toggleExpanded(QStringLiteral("gA"));
    model.toggleExpanded(QStringLiteral("gB"));
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), true);
    QCOMPARE(model.data(model.index(1, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), true);

    model.collapseAll();
    QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), false);
    QCOMPARE(model.data(model.index(1, 0), static_cast<int>(vast::NotificationStackModel::Roles::ExpandedRole)).toBool(), false);
}

QTEST_GUILESS_MAIN(TestNotificationStackModel)
#include "tst_notification_stack_model.moc"
