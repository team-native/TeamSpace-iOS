import XCTest
@testable import TeamSpace

@MainActor
final class WorkspaceTests: XCTestCase {
    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        return Calendar.current.date(from: components) ?? Date()
    }

    // MARK: 07-1 내 공간 대시보드

    func testHomeLoadsFigmaSummary() async throws {
        let user = AuthUser(id: 1, name: "옥물결", roles: [.member])
        let viewModel = makeContainer().makeWorkspaceHomeViewModel(user: user)

        await viewModel.load()

        let home = try XCTUnwrap(viewModel.state.value)
        XCTAssertEqual(home.affiliation, "Native / Design", "GET /me 의 dept")
        XCTAssertEqual(home.todo.todayCount, 2, "GET /me/summary 의 todos.today")
        XCTAssertEqual(home.receivedApproval?.documentId, 11, "가장 최근에 받은 대기 결재 — 누르면 05 결재 상세")
        XCTAssertEqual(home.receivedApproval?.waitingCount, 2)
        XCTAssertEqual(home.submittedDocument?.documentId, 1, "가장 최근에 제출한 문서 (임시 저장 제외)")
        XCTAssertEqual(home.submittedDocument?.currentApproverName, "안율")
        XCTAssertEqual(home.projects.map(\.progress), [68, 85])
        XCTAssertEqual(home.projects.first?.pmName, "박도윤")
        XCTAssertEqual(home.records.proposalCount, 3, "GET /me/summary 의 myProposals")
        XCTAssertNotNil(home.records.latestPost, "GET /posts?mine=true")
        XCTAssertTrue(home.schedules.contains { $0.title == "Book-on QA 점검" }, "오후 3시 전에는 오늘 일정 2개가 먼저 보여서 전체 목록에서 찾아요")
        XCTAssertLessThanOrEqual(viewModel.upcomingSchedules.count, WorkspaceHomeViewModel.scheduleLimit)
        XCTAssertTrue(home.schedules.allSatisfy { $0.startsAt >= Date().addingTimeInterval(-60) }, "지금 이후 일정만")
        XCTAssertEqual(home.schedules.map(\.startsAt), home.schedules.map(\.startsAt).sorted(), "가까운 일정이 위로")
        XCTAssertEqual(viewModel.greeting, "옥물결 님, 오늘도 차근차근")
        XCTAssertEqual(user.workspaceRoleSummary, "일반 사용자 · 추가 운영 권한 없음")
    }

    func testDisplayTexts() {
        let submitted = WorkspaceSubmittedDocument(
            documentId: 1, title: "Book-on 테스트 기기 구매", amount: 420_000,
            submittedAt: date(2026, 10, 14), status: .reviewing, currentApproverName: "이시우"
        )
        XCTAssertEqual(submitted.metaText, "420,000원 · 10.14 제출 · 이시우 검토 중")

        let schedule = WorkspaceSchedule(
            id: 1, scope: .personal, title: "Book-on QA 점검",
            startsAt: date(2026, 10, 23, 15), endsAt: date(2026, 10, 23, 16), place: "온라인", note: "변경자 이시우"
        )
        XCTAssertEqual(schedule.badgeText, "10.23 · 개인 업무")
        XCTAssertEqual(schedule.metaText, "15:00–16:00 · 온라인 · 변경자 이시우")

        let records = WorkspaceRecords(
            latestPost: nil,
            proposalCount: 3,
            latestProposal: WorkspaceProposalPreview(title: "회의실 예약 현황을 한눈에 보고 싶어요", status: .reviewing, recommendCount: 32),
            inquiries: [
                WorkspaceInquiryPreview(title: "회의실 예약 기준", status: .answered),
                WorkspaceInquiryPreview(title: "안내 자료", status: .reviewing)
            ]
        )
        XCTAssertEqual(records.proposalText, "회의실 예약 현황을 한눈에… · 검토 중 · 추천 32")
        XCTAssertEqual(records.inquiryText, "회의실 예약 기준 · 답변 완료 / 안내 자료 · 검토 중")
        XCTAssertEqual(records.postText, "아직 남긴 글이 없어요.")
    }

    func testRoleSummaryByRole() {
        XCTAssertEqual(AuthUser(id: 1, name: "a", roles: [.member, .pm]).workspaceRoleSummary, "PM · 프로젝트 관리 · 결재 권한")
        XCTAssertEqual(AuthUser(id: 1, name: "a", roles: [.fa]).workspaceRoleSummary, "FA · 재무 상세 열람 권한")
    }

    // MARK: 07-2 나의 To-do

    func testTodoSectionsMatchFigma() async {
        let viewModel = makeContainer().makeTodoListViewModel(userName: "옥물결")

        await viewModel.load()

        XCTAssertEqual(viewModel.sections.map(\.kind), [.today, .upcoming, .done])
        XCTAssertEqual(viewModel.sections.first?.items.map(\.title), ["인원 지원 요청 검토", "QA 체크리스트 정리"])
        XCTAssertEqual(TodoSection.Kind.allCases.map { viewModel.count(of: $0) }, [2, 1, 1])
        XCTAssertEqual(viewModel.sections.first?.items.first?.badgeTitle(), "미완료 · 결재 대기")
        XCTAssertEqual(viewModel.sections.first?.items.first?.linkRoute, .approvalDetail(documentId: 11))
    }

    func testToggleMovesTodoToDoneAndBack() async {
        let viewModel = makeContainer().makeTodoListViewModel(userName: "옥물결")
        await viewModel.load()
        guard let todo = viewModel.sections.first?.items.first else { return XCTFail("오늘 할 일이 있어야 해요") }

        await viewModel.toggle(todo)
        XCTAssertEqual(viewModel.count(of: .today), 1)
        XCTAssertEqual(viewModel.count(of: .done), 2)

        guard let done = viewModel.sections.last?.items.first(where: { $0.id == todo.id }) else {
            return XCTFail("완료 섹션으로 옮겨져야 해요")
        }
        await viewModel.toggle(done)
        XCTAssertEqual(viewModel.count(of: .today), 2)
    }

    func testQuickAddValidationAndAdd() async {
        let viewModel = makeContainer().makeTodoListViewModel(userName: "옥물결")
        await viewModel.load()

        viewModel.newTitle = "   "
        XCTAssertFalse(viewModel.canAdd)
        XCTAssertEqual(AddTodoUseCase.validationMessage(title: String(repeating: "가", count: 41)), "제목은 40자까지 쓸 수 있어요.")

        viewModel.newTitle = "  회의록 정리  "
        viewModel.newProjectName = "Book-on"
        await viewModel.add()

        XCTAssertEqual(viewModel.count(of: .today), 3)
        XCTAssertTrue(viewModel.sections.first?.items.contains { $0.title == "회의록 정리" } ?? false, "앞뒤 공백은 빼고 저장")
        XCTAssertEqual(viewModel.newTitle, "", "추가하면 입력을 비워요")
        XCTAssertNil(viewModel.newProjectName)
    }

    func testServerTodoDecodingAndApprovalTodoStaysLocal() async throws {
        let json = #"{"items":[{"id":"7","title":"QA","dueDate":"2026-10-20","projectName":"Book-on","category":"프로젝트 업무","status":"미완료","completedAt":null,"createdAt":"2026-10-19T09:00:00.123456"},{"id":"approval:11","title":"인원 지원 요청 검토","status":"미완료","category":"결재","sourceType":"approval","sourceId":"11","createdAt":"2026-10-19T09:00:00"},{"id":"8","title":"회의","dueAt":"2026-10-21T15:00:00+09:00","category":"일정","status":"완료","completedAt":"2026-10-21T16:00:00+09:00"}],"nextCursor":null}"#
        let items = try JSONCoder.makeDecoder().decode(CursorPageDTO<ServerTodoDTO>.self, from: Data(json.utf8)).items.compactMap { $0.toEntity() }

        XCTAssertEqual(items.map(\.id), [7, -11, 8], "결재 할 일은 결재 id 를 음수로")
        XCTAssertEqual(items[0].linkKind, .checklist)
        XCTAssertFalse(items[0].hasTime, "날짜만 있으면 시간 없음")
        XCTAssertEqual(items[1].linkKind, .approval)
        XCTAssertEqual(items[1].linkedId, 11)
        XCTAssertTrue(items[2].hasTime)
        XCTAssertEqual(items[2].status, .done)

        let toggled = try await makeContainer().toggleTodoUseCase.execute(items[1])
        XCTAssertEqual(toggled.status, .done, "결재 할 일은 서버에 보내지 않고 화면에서만 체크해요")

        let request = ServerTodoCreateRequestDTO(TodoDraft(title: "정리", dueAt: Date(), projectName: nil, linkKind: .manual))
        XCTAssertEqual(request.category, "개인 업무")
        XCTAssertEqual(request.dueDate.count, 10, "YYYY-MM-DD")
    }

    func testTodoMetaText() {
        let now = date(2026, 10, 16, 12)
        let checklist = TodoItem(
            id: 1, title: "QA", dueAt: date(2026, 10, 16, 18), hasTime: true, endsAt: nil, place: nil,
            projectName: "Book-on", linkKind: .checklist, linkedId: 1, status: .open, completedAt: nil
        )
        XCTAssertEqual(checklist.metaText(now: now), "오늘 18:00 · Book-on · 프로젝트 업무")

        let schedule = TodoItem(
            id: 2, title: "QA 점검", dueAt: date(2026, 10, 23, 15), hasTime: true, endsAt: date(2026, 10, 23, 16),
            place: "온라인", projectName: "Book-on", linkKind: .schedule, linkedId: 1, status: .open, completedAt: nil
        )
        XCTAssertEqual(schedule.metaText(now: now), "10.23 15:00–16:00 · 온라인 · Book-on")
        XCTAssertEqual(schedule.badgeTitle(now: now), "예정")
    }

    // MARK: 07-3 내 공간 · 07-6 참여 프로젝트

    func testMenuShowsWaitingApprovalsAndAffiliation() async {
        let viewModel = makeContainer().makeWorkspaceMenuViewModel(user: AuthUser(id: 1, name: "옥물결", roles: [.member]))

        await viewModel.load()

        XCTAssertEqual(viewModel.affiliation, "Native / Design")
        XCTAssertEqual(viewModel.waitingApprovals.count, 2, "검토 대기 · 검토 중인 받은 결재만")
        XCTAssertEqual(viewModel.latestWaiting?.title, "Book-on 프로젝트 인력 지원", "가장 최근 요청이 위로")
    }

    func testJoinedProjects() async {
        let viewModel = makeContainer().makeWorkspaceProjectsViewModel()

        await viewModel.load()

        XCTAssertEqual(viewModel.projects.map(\.name), ["Book-on", "Native 팀스페이스"])
        XCTAssertEqual(viewModel.projects.first?.initial, "B")
        XCTAssertEqual(viewModel.projects.first?.periodText, "독서 기록 앱 · 2026.07 – 2026.11", "desc 의 기간을 읽어요")
        XCTAssertEqual(viewModel.projects.last?.periodText, "내부 운영 플랫폼 · 12.04 오픈", "기간이 없으면 due")
        XCTAssertEqual(viewModel.projects.last?.status, .inProgress, "마무리는 진행 중")
        XCTAssertEqual(ProjectRunStatus.inProgress.badgeTitle, "진행 중")
        XCTAssertEqual(ProjectRunStatus(serverValue: "완료"), .completed)
    }

    // MARK: 07-4 내가 제출한 문서 · 07-5 임시 저장

    func testMyDocumentsFilterAndSearch() async {
        let viewModel = makeContainer().makeMyDocumentsViewModel()
        await viewModel.load()

        XCTAssertEqual(viewModel.documents.count, 7, "내가 올린 결재와 같은 문서")
        XCTAssertEqual(viewModel.kindFilters, [nil, .expense])

        viewModel.statusFilter = .draft
        XCTAssertEqual(viewModel.documents.map(\.title), ["11월 워크숍 장소 대관"])
        XCTAssertEqual(viewModel.documents.first?.linkRoute, .workspaceDrafts)

        viewModel.statusFilter = nil
        viewModel.query = "book-on"
        XCTAssertEqual(viewModel.documents.map(\.title), ["Book-on 테스트 기기 구매"], "대소문자 구분 없이 제목 · 프로젝트 검색")
    }

    func testMyDocumentFromServerLine() throws {
        func decode(_ json: String) throws -> ServerApprovalDTO {
            try JSONCoder.makeDecoder().decode(ServerApprovalDTO.self, from: Data(json.utf8))
        }
        let line = #"[{"who":"옥물결","userId":1,"role":"기안","state":"done","at":"2026-10-14T09:00:00+09:00"},"#
        let reviewing = try decode(#"{"id":"1","kind":"비용 승인","title":"구매","amountValue":420000,"status":"검토 중","project":"Book-on","date":"2026-10-14T09:00:00+09:00","line":"# + line
            + #"{"who":"안율","userId":21,"role":"검토","state":"done","at":"2026-10-15T10:00:00+09:00"},{"who":"김민준","userId":22,"role":"승인","state":"now","at":"검토 중"}]}"#)
            .toMyDocument()
        XCTAssertEqual(reviewing?.currentApprover?.text, "김민준", "지금(now) 차례인 사람")
        XCTAssertEqual(reviewing?.currentStepTitle, "2차 승인 중")
        XCTAssertEqual(reviewing?.projectName, "Book-on")
        XCTAssertNotNil(reviewing?.submittedAt)

        let rejected = try decode(#"{"id":"3","kind":"비용 승인","title":"구독","status":"반려","rejectReason":"근거 보완","line":"# + line
            + #"{"who":"안율","userId":21,"role":"검토","state":"done","at":"2026-10-15T10:00:00+09:00"},{"who":"김민준","userId":22,"role":"승인","state":"wait","at":"대기"}]}"#)
            .toMyDocument()
        XCTAssertEqual(rejected?.decidedBy?.text, "안율", "마지막으로 처리한 사람")
        XCTAssertEqual(rejected?.rejectReason, "근거 보완")
        XCTAssertNil(rejected?.currentApprover)

        let deletedDraft = try decode(#"{"id":"9","kind":"비용 승인","title":"초안","status":"취소","line":"# + line.dropLast() + "]}")
        XCTAssertNil(deletedDraft.toMyDocument(), "취소한 임시 저장은 지운 것으로 보고 빼요")
    }

    func testMyDocumentProgressText() {
        let reviewing = MyDocument(
            id: 1, kind: .expense, title: "Book-on 테스트 기기 구매", amount: 420_000, status: .reviewing,
            projectName: "Book-on", summary: nil, submittedAt: date(2026, 10, 14), updatedAt: date(2026, 10, 14),
            currentApprover: DocumentPerson(name: "이시우", department: "PMO"), currentStepTitle: nil,
            decidedBy: nil, decidedAt: nil, rejectReason: nil
        )
        XCTAssertEqual(reviewing.headerText, "예산 품의서 · 제출 2026.10.14")
        XCTAssertEqual(reviewing.progressText, "420,000원 · 현재 결재자 이시우 · PMO")
        XCTAssertEqual(reviewing.linkTitle, "진행 상황 확인")

        let rejected = MyDocument(
            id: 3, kind: .expense, title: "디자인 툴 구독 예산", amount: nil, status: .rejected,
            projectName: nil, summary: nil, submittedAt: date(2026, 10, 10), updatedAt: date(2026, 10, 12),
            currentApprover: nil, currentStepTitle: nil, decidedBy: DocumentPerson(name: "김민준", department: "FA"),
            decidedAt: date(2026, 10, 12), rejectReason: "산출 근거를 보완해 주세요."
        )
        XCTAssertEqual(rejected.progressText, "김민준 · FA · 10.12 반려 사유: 산출 근거를 보완해 주세요.")
        XCTAssertEqual(rejected.linkRoute, .approvalDetail(documentId: 3))
    }

    func testDraftDeleteRemovesOnlyDrafts() async {
        let container = makeContainer()
        let viewModel = container.makeDraftDocumentsViewModel()
        await viewModel.load()
        XCTAssertEqual(viewModel.drafts.map(\.title), ["11월 워크숍 장소 대관"])
        XCTAssertEqual(viewModel.drafts.first?.kind.composeKind, .expense)

        viewModel.pendingDelete = viewModel.drafts.first
        await viewModel.confirmDelete()

        guard case .empty = viewModel.state else { return XCTFail("지우고 나면 빈 화면") }
        XCTAssertNil(viewModel.pendingDelete)

        let submitted = MyDocument(
            id: 1, kind: .expense, title: "t", amount: nil, status: .pending, projectName: nil, summary: nil,
            submittedAt: Date(), updatedAt: Date(), currentApprover: nil, currentStepTitle: nil,
            decidedBy: nil, decidedAt: nil, rejectReason: nil
        )
        do {
            try await container.deleteDraftUseCase.execute(submitted)
            XCTFail("제출한 문서는 지울 수 없어요")
        } catch {
            XCTAssertEqual(error as? AppError, .invalidInput("제출한 문서는 삭제할 수 없어요. 결재 상세에서 요청을 취소해 주세요."))
        }
    }

    // MARK: 07-7 ~ 07-9 일정

    func testCalendarShowsTodayEvents() async {
        let viewModel = makeContainer().makeScheduleCalendarViewModel()

        await viewModel.load()

        XCTAssertEqual(viewModel.selectedEvents.map(\.title), ["Book-on 디자인 리뷰", "iOS 스터디"])
        XCTAssertEqual(viewModel.selectedEvents.first?.listMetaText, "15:00 – 16:00 · 온라인")
        XCTAssertFalse(viewModel.selectedEvents.first?.opensFullDetail ?? true, "개인 일정은 07-9 시트")
        XCTAssertTrue(viewModel.selectedEvents.last?.opensFullDetail ?? false, "Native 일정은 07-8 상세")
        let monthDays = viewModel.days.filter(\.isInMonth).map(\.date)
        XCTAssertEqual(monthDays.count, Calendar.current.range(of: .day, in: .month, for: Date())?.count)
        XCTAssertEqual(viewModel.days.firstIndex(where: \.isInMonth), Calendar.current.component(.weekday, from: monthDays[0]) - 1, "일요일부터 시작")
        XCTAssertEqual(viewModel.days.count % 7, 0, "마지막 주는 다음 달 날짜로 채워요")
        XCTAssertEqual(Calendar.current.component(.weekday, from: viewModel.days[0].date), 1)
        XCTAssertTrue(viewModel.isShowingThisMonth)
    }

    func testRespondFromSheet() async {
        // 오늘 0시 기준으로 보면 오늘 일정은 아직 끝나지 않았어요. (테스트 실행 시각과 무관하게)
        let container = makeContainer()
        let viewModel = ScheduleCalendarViewModel(
            fetchSchedulesUseCase: container.fetchSchedulesUseCase,
            respondScheduleUseCase: container.respondScheduleUseCase,
            now: { Calendar.current.startOfDay(for: Date()) }
        )
        await viewModel.load()
        viewModel.sheetEvent = viewModel.selectedEvents.first

        await viewModel.respond(.attend)

        XCTAssertNil(viewModel.sheetEvent, "응답하면 시트를 닫아요")
        XCTAssertEqual(viewModel.selectedEvents.first?.myResponse, .attend)
    }

    func testCannotRespondToEndedSchedule() async {
        let ended = ScheduleEvent(
            id: 5, scope: .personal, title: "지난 일정", startsAt: date(2026, 10, 1, 10), endsAt: date(2026, 10, 1, 11),
            place: "온라인", placeDetail: nil, organizerName: "a", participantCount: 1, isChanged: false
        )
        do {
            _ = try await makeContainer().respondScheduleUseCase.execute(ended, response: .attend, now: date(2026, 10, 2))
            XCTFail("끝난 일정에는 응답할 수 없어요")
        } catch {
            XCTAssertEqual(error as? AppError, .invalidInput("이미 끝난 일정이에요."))
        }
    }

    func testScheduleDetailAndReminders() async {
        let container = makeContainer()
        let viewModel = container.makeScheduleDetailViewModel(scheduleId: 2)

        await viewModel.load()

        XCTAssertEqual(viewModel.detail?.event.title, "Native 전체 회의")
        XCTAssertEqual(viewModel.detail?.agenda.count, 4, "agenda 의 \"14:00–14:20 제목\" 줄은 안건 시간표로")
        XCTAssertEqual(viewModel.detail?.agenda.first?.title, "팀 운영 소식 공유")
        XCTAssertEqual(viewModel.detail?.summary, "팀의 진행 상황을 나누고 다음 달에 함께할 일을 정해요.")
        XCTAssertEqual(viewModel.detail?.agendaNote, "프로젝트별 공유 자료는 회의 전날까지 남겨주세요.")
        XCTAssertEqual(viewModel.detail?.history, [], "서버에 변경 이력이 없어요")
        XCTAssertEqual(viewModel.detail?.audience, "전체 구성원", "서버 audience \"전체\"")
        XCTAssertEqual(viewModel.detail?.reminders, [], "서버 리마인더는 처음엔 모두 꺼져 있어요")

        viewModel.openReminderEditor()
        viewModel.toggleReminder(.tenMinutesBefore)
        viewModel.toggleReminder(.dayBefore)
        await viewModel.saveReminders()

        XCTAssertEqual(viewModel.detail?.reminders, [.dayBefore, .tenMinutesBefore], "이른 순으로 저장")
        XCTAssertFalse(viewModel.isReminderEditorPresented)

        let reopened = container.makeScheduleDetailViewModel(scheduleId: 2)
        await reopened.load()
        XCTAssertEqual(reopened.detail?.reminders, [.dayBefore, .tenMinutesBefore], "PATCH /events/{id}/reminders 로 서버에 남아요")
    }

    func testReminderBody() throws {
        let data = try JSONEncoder().encode(ServerEventRemindersDTO([.tenMinutesBefore, .dayBefore]))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Bool])
        XCTAssertEqual(json, ["oneDayBefore": true, "oneHourBefore": false, "tenMinutesBefore": true])
    }

    func testServerEventDecoding() throws {
        let json = Data(#"""
        {"items":[
          {"id":"9","title":"해커톤","date":"2026-11-07","start":"10:00","end":"18:00","place":"3층 · 대회의실","host":"PMO","scope":"팀","rsvp":true,"myRsvp":"불참","rsvpCount":12},
          {"id":10,"title":"멘토링","date":"2026-11-08","time":"11.08 (일) 19:00 – 20:30","kind":"프로젝트","rsvpCount":0},
          {"id":"11","title":"종일 행사","date":"2026-11-09"},
          {"id":"12","title":"날짜 없음"}
        ],"nextCursor":null}
        """#.utf8)
        let page = try JSONCoder.makeDecoder().decode(CursorPageDTO<ServerEventDTO>.self, from: json)
        let events = page.items.compactMap { $0.toEntity() }
        var seoul = Calendar(identifier: .gregorian)
        seoul.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date? {
            seoul.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))
        }

        XCTAssertEqual(events.count, 3, "날짜가 없는 일정은 달력에 놓을 수 없어 빼요")
        XCTAssertEqual(events[0].scope, .team)
        XCTAssertEqual(events[0].startsAt, at(7, 10))
        XCTAssertEqual(events[0].endsAt, at(7, 18))
        XCTAssertEqual(events[0].place, "3층")
        XCTAssertEqual(events[0].placeDetail, "대회의실")
        XCTAssertEqual(events[0].myResponse, .decline)
        XCTAssertEqual(events[0].participantCount, 12)
        XCTAssertEqual(events[1].scope, .personal, "프로젝트 일정은 개인 일정처럼 시트로 열어요")
        XCTAssertEqual(events[1].startsAt, at(8, 19), "start 가 없으면 time 문자열에서 읽어요")
        XCTAssertEqual(events[1].endsAt, at(8, 20, 30))
        XCTAssertNil(events[1].myResponse)
        XCTAssertEqual(events[2].startsAt, at(9, 0), "시간이 없으면 종일")
        XCTAssertEqual(ScheduleResponse.attend.serverValue, "참석")
    }

    // MARK: 07-10 ~ 07-12 내 활동

    func testActivitySummaryUsesLiveCounts() async {
        let viewModel = makeContainer().makeActivitySummaryViewModel()

        await viewModel.load()

        XCTAssertEqual(viewModel.state.value?.unreadNotificationCount, 5, "알림 센터와 같은 안 읽은 알림 수")
        XCTAssertEqual(viewModel.state.value?.submittedDocumentCount, 7, "서버(/me/summary submittedApprovals)는 임시 저장도 세요")
        XCTAssertEqual(viewModel.state.value?.postCount, 3)
    }

    func testMyPostsTabsAndTexts() async {
        let viewModel = makeContainer().makeMyPostsViewModel(userName: "옥물결")

        await viewModel.load()

        XCTAssertEqual(viewModel.title(for: .posts), "글 3")
        XCTAssertEqual(viewModel.title(for: .comments), "댓글 4")
        XCTAssertEqual(viewModel.posts.first?.title, "이번 주 함께 읽을 책 추천해요", "최근 글이 위로")
        XCTAssertEqual(viewModel.posts.first?.statsText, "좋아요 8 · 댓글 3 · 조회 41")
        XCTAssertEqual(viewModel.posts[1].statsText, "좋아요 12 · 댓글 6 · 공개 표시: 익명")
        XCTAssertEqual(viewModel.posts[2].statsText, "좋아요 5 · 댓글 2 · 첨부 1개")
        XCTAssertTrue(viewModel.posts[1].metaText(authorName: "옥물결").hasSuffix("나만 보는 익명 기록"))
        XCTAssertEqual(viewModel.comments.first?.quoteText, "“예약 기준이 정리되면 좋겠어요.”")
        XCTAssertEqual(viewModel.comments.first?.postId, 22, "글 id 는 href 끝 숫자")
        XCTAssertNil(viewModel.comments[2].postId, "href 가 없으면 이동하지 않아요")
        XCTAssertFalse(viewModel.comments.first?.metaText.hasPrefix(" · ") ?? true, "글 제목이 없으면 날짜부터")
    }

    func testMyProposalsFilter() async {
        let viewModel = makeContainer().makeMyProposalsViewModel(userName: "옥물결")

        await viewModel.load()

        XCTAssertEqual(ProposalFilter.allCases.map { viewModel.count(of: $0) }, [3, 2, 1])
        XCTAssertEqual(viewModel.subtitle, "옥물결 님이 작성한 운영 제안 3개")
        viewModel.filter = .answered
        XCTAssertEqual(viewModel.proposals.map(\.title), ["집중 업무 시간을 캘린더에 표시해요"])
        XCTAssertEqual(viewModel.proposals.first?.linkTitle, "운영 답변 확인")
    }

    // MARK: 07-13 ~ 07-17 프로필 · 설정 · 권한

    func testProfileEditAndSave() async {
        let container = makeContainer()
        let viewModel = container.makeProfileEditViewModel()
        await viewModel.load()

        XCTAssertEqual(viewModel.profile?.affiliation, "Native · Design")
        XCTAssertEqual(viewModel.interests, ["UI", "타이포"])
        XCTAssertFalse(viewModel.hasChanges, "처음에는 저장할 게 없어요")

        viewModel.newInterest = " #모션 "
        viewModel.addInterest()
        XCTAssertEqual(viewModel.interests, ["UI", "타이포", "모션"], "# 과 공백은 빼고 저장")

        viewModel.newInterest = "UI"
        viewModel.addInterest()
        XCTAssertEqual(viewModel.errorMessage, "이미 추가한 관심사예요.")

        viewModel.intro = "  디자인 시스템 좋아해요  "
        viewModel.changeBackground()
        XCTAssertEqual(viewModel.avatarBackground, .blue)
        await viewModel.save()

        let reloaded = container.makeProfileEditViewModel()
        await reloaded.load()
        XCTAssertEqual(reloaded.profile?.intro, "디자인 시스템 좋아해요", "저장한 내용이 다시 불러와져요")
        XCTAssertEqual(reloaded.profile?.avatarBackground, .blue)
        XCTAssertEqual(reloaded.interests.count, 3)
    }

    func testServerProfileDecoding() throws {
        let json = Data(#"{"id":"3","name":"양지우","email":"a@gsm.hs.kr","dept":"","bio":"","interests":["iOS"],"roles":["Member"],"lead":false}"#.utf8)
        let profile = try JSONCoder.makeDecoder().decode(ServerProfileDTO.self, from: json).toEntity()

        XCTAssertEqual(profile.name, "양지우")
        XCTAssertEqual(profile.affiliation, "Native", "소속(dept)이 비어 있으면 Native 만")
        XCTAssertEqual(profile.intro, "")
        XCTAssertEqual(profile.interests, ["iOS"])
        XCTAssertEqual(profile.avatarBackground, .gray, "배경색은 서버에 없으면 회색")

        let body = try JSONEncoder().encode(ServerProfilePatchRequestDTO(ProfileUpdate(intro: "안녕", interests: ["UI"], avatarBackground: .pink)))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["bio"] as? String, "안녕", "한 줄 소개는 bio 로 보내요")
        XCTAssertEqual(object["avatarBackground"] as? String, "PINK")
    }

    func testProfileValidation() {
        XCTAssertThrowsError(try UpdateProfileUseCase.normalizedInterest("열한글자가넘는관심사입니다", existing: []))
        XCTAssertThrowsError(try UpdateProfileUseCase.normalizedInterest("새것", existing: ["a", "b", "c", "d", "e"]))
        XCTAssertEqual(AvatarBackground.pink.next, .white, "분홍 다음은 흰색")
        XCTAssertEqual(AvatarBackground.white.next, .gray, "마지막 색 다음은 처음 색")
    }

    func testPermissionsTexts() {
        let member = AuthUser(id: 1, name: "옥물결", roles: [.member])
        XCTAssertEqual(member.roleTitle, "구성원")
        XCTAssertEqual(member.extraPermissionText, "없음")
        XCTAssertEqual(member.allowedFeatures.count, 6)

        let pm = AuthUser(id: 2, name: "이시우", roles: [.member, .pm])
        XCTAssertEqual(pm.roleTitle, "PM")
        XCTAssertEqual(pm.extraPermissionText, "결재 · 프로젝트 관리")
        XCTAssertEqual(AppAppearance.system.colorScheme, nil)
        XCTAssertEqual(AppAppearance.dark.colorScheme, .dark)
    }
}

/// 탭 정리 — 결재 탭 대신 커뮤니티, 결재 · 운영 관리는 내 공간 묶음으로
@MainActor
final class MainTabLayoutTests: XCTestCase {
    func testTabsFollowWebHeader() {
        XCTAssertEqual(MainTab.allCases.map(\.title), ["홈", "재무", "커뮤니티", "문서함", "내 공간"])
    }

    func testCommunityMenusMatchWeb() {
        XCTAssertEqual(CommunityMenu.allCases.map(\.title), ["게시판", "운영 제안", "문의·건의", "공지"])
        XCTAssertEqual(CommunityMenu.allCases.map(\.route), [.board, .proposals, .myInquiries, .notices])
    }

    func testMemberWorkspaceGroupsHaveApprovalAndNoAdmin() {
        let groups = WorkspaceMenuGroup.groups(for: AuthUser(id: 1, name: "옥물결", roles: [.member]))
        XCTAssertEqual(groups.map(\.title), ["내 업무", "팀"])
        XCTAssertEqual(groups.first?.rows.first?.route, .approvals, "결재는 내 공간 맨 위")
        XCTAssertFalse(groups.flatMap(\.rows).contains { $0.route == .board }, "게시판은 커뮤니티 탭으로")
    }

    func testAdminSeesOperationsGroup() {
        let groups = WorkspaceMenuGroup.groups(for: AuthUser(id: 1, name: "관리자", roles: [.admin]))
        XCTAssertEqual(groups.last?.title, "운영 관리")
        XCTAssertTrue(groups.last?.rows.contains { $0.route == .memberAdmin } ?? false)
    }
}
