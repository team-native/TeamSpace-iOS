import Foundation

/// 의존성 조립소. 싱글톤(shared) 없이 앱 시작 시 한 번 만들어 생성자로 주입합니다.
final class DIContainer {
    private let tokenStorage: TokenStorage
    private let authRepository: AuthRepository
    private let notificationRepository: NotificationRepository
    private let notificationSettingsRepository: NotificationSettingsRepository
    private let notificationPermissionRepository: NotificationPermissionRepository
    private let pushTokenRepository: PushTokenRepository
    private let dashboardRepository: DashboardRepository
    private let memberRepository: MemberRepository
    private let memberAdminRepository: MemberAdminRepository
    private let financeRepository: FinanceRepository
    private let approvalRepository: ApprovalRepository
    private let libraryRepository: LibraryRepository
    private let recentSearchRepository: RecentSearchRepository
    private let workspaceRepository: WorkspaceRepository
    private let projectRepository: ProjectRepository
    private let ruleRepository: RuleRepository
    private let boardRepository: BoardRepository
    private let noticeRepository: NoticeRepository
    private let inquiryRepository: InquiryRepository
    private let proposalRepository: ProposalRepository
    private let signupRequestRepository: SignupRequestRepository
    private let financePermissionRepository: FinancePermissionRepository
    private let bankImportRepository: BankImportRepository
    private let payoutRepository: PayoutRepository
    private let uploadRepository: UploadRepository
    private let searchRepository: SearchRepository
    private let boardRecentSearchRepository: RecentSearchRepository
    private let postDraftRepository: PostDraftRepository
    private let proposalDraftRepository: ProposalDraftRepository

    private let apiClient: APIClient

    /// 프로필 사진 주소(`/people/{id}/photo`)를 풀 서버 주소
    var photoBaseURL: URL { apiClient.baseURL }

    init(
        apiClient: APIClient,
        tokenStorage: TokenStorage,
        notificationSettingsRepository: NotificationSettingsRepository = UserDefaultsNotificationSettingsRepository(),
        notificationPermissionRepository: NotificationPermissionRepository = SystemNotificationPermissionRepository(),
        recentSearchRepository: RecentSearchRepository = UserDefaultsRecentSearchRepository(),
        boardRecentSearchRepository: RecentSearchRepository = UserDefaultsRecentSearchRepository(
            key: UserDefaultsRecentSearchRepository.boardKey
        ),
        postDraftRepository: PostDraftRepository = UserDefaultsPostDraftRepository(),
        proposalDraftRepository: ProposalDraftRepository = UserDefaultsProposalDraftRepository()
    ) {
        self.apiClient = apiClient
        self.tokenStorage = tokenStorage
        self.authRepository = AuthRepositoryImpl(client: apiClient)
        self.notificationRepository = NotificationRepositoryImpl(client: apiClient)
        self.notificationSettingsRepository = NotificationSettingsRepositoryImpl(
            client: apiClient,
            cache: notificationSettingsRepository
        )
        self.notificationPermissionRepository = notificationPermissionRepository
        self.pushTokenRepository = PushTokenRepositoryImpl(client: apiClient)
        self.dashboardRepository = DashboardRepositoryImpl(client: apiClient)
        self.memberRepository = MemberRepositoryImpl(client: apiClient)
        self.memberAdminRepository = MemberAdminRepositoryImpl(client: apiClient)
        self.financeRepository = FinanceRepositoryImpl(client: apiClient)
        self.approvalRepository = ApprovalRepositoryImpl(client: apiClient)
        self.libraryRepository = LibraryRepositoryImpl(client: apiClient)
        self.recentSearchRepository = recentSearchRepository
        self.workspaceRepository = WorkspaceRepositoryImpl(client: apiClient)
        self.projectRepository = ProjectRepositoryImpl(client: apiClient)
        self.ruleRepository = RuleRepositoryImpl(client: apiClient)
        self.boardRepository = BoardRepositoryImpl(client: apiClient)
        self.noticeRepository = NoticeRepositoryImpl(client: apiClient)
        self.inquiryRepository = InquiryRepositoryImpl(client: apiClient)
        self.proposalRepository = ProposalRepositoryImpl(client: apiClient)
        self.signupRequestRepository = SignupRequestRepositoryImpl(client: apiClient)
        self.financePermissionRepository = FinancePermissionRepositoryImpl(client: apiClient)
        self.bankImportRepository = BankImportRepositoryImpl(client: apiClient)
        self.payoutRepository = PayoutRepositoryImpl(client: apiClient)
        self.uploadRepository = UploadRepositoryImpl(client: apiClient)
        self.searchRepository = SearchRepositoryImpl(client: apiClient)
        self.boardRecentSearchRepository = boardRecentSearchRepository
        self.postDraftRepository = postDraftRepository
        self.proposalDraftRepository = proposalDraftRepository
    }

    /// xcconfig 의 USE_MOCK_API / API_BASE_URL 에 따라 실서버 또는 Mock 서버를 씁니다.
    static func make(configuration: AppConfiguration = .current) -> DIContainer {
        let tokenStorage = KeychainRepository()
        let apiClient: APIClient
        var recentSearchSeed: [String] = []
        var boardSearchSeed: [String] = []
        if !configuration.usesMockAPI, let baseURL = configuration.apiBaseURL {
            apiClient = APIClient(baseURL: baseURL, transport: URLSessionTransport(), tokenStorage: tokenStorage)
        } else {
            apiClient = APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(), tokenStorage: tokenStorage)
            recentSearchSeed = MockDocStore.recentKeywords
            boardSearchSeed = MockBoardStore.recentKeywords
        }
        return DIContainer(
            apiClient: apiClient,
            tokenStorage: tokenStorage,
            recentSearchRepository: UserDefaultsRecentSearchRepository(seed: recentSearchSeed),
            boardRecentSearchRepository: UserDefaultsRecentSearchRepository(
                key: UserDefaultsRecentSearchRepository.boardKey,
                seed: boardSearchSeed
            )
        )
    }

    /// Preview 전용 (Mock 서버 + 메모리 토큰 + 가짜 알림 권한)
    static func preview(permission: NotificationPermissionStatus = .notDetermined) -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let apiClient = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 300_000_000),
            tokenStorage: tokenStorage
        )
        return DIContainer(
            apiClient: apiClient,
            tokenStorage: tokenStorage,
            notificationSettingsRepository: UserDefaultsNotificationSettingsRepository(
                defaults: UserDefaults(suiteName: "preview.notification.settings") ?? .standard
            ),
            notificationPermissionRepository: MockNotificationPermissionRepository(status: permission),
            recentSearchRepository: UserDefaultsRecentSearchRepository(
                defaults: UserDefaults(suiteName: "preview.library.search") ?? .standard,
                seed: MockDocStore.recentKeywords
            ),
            boardRecentSearchRepository: UserDefaultsRecentSearchRepository(
                defaults: UserDefaults(suiteName: "preview.board.search") ?? .standard,
                key: UserDefaultsRecentSearchRepository.boardKey,
                seed: MockBoardStore.recentKeywords
            ),
            postDraftRepository: UserDefaultsPostDraftRepository(
                defaults: UserDefaults(suiteName: "preview.board.draft") ?? .standard
            ),
            proposalDraftRepository: UserDefaultsProposalDraftRepository(
                defaults: UserDefaults(suiteName: "preview.proposal.draft") ?? .standard
            )
        )
    }

    var loginUseCase: LoginUseCase {
        LoginUseCase(authRepository: authRepository, tokenStorage: tokenStorage)
    }

    var restoreSessionUseCase: RestoreSessionUseCase {
        RestoreSessionUseCase(authRepository: authRepository, tokenStorage: tokenStorage)
    }

    var logoutUseCase: LogoutUseCase {
        LogoutUseCase(tokenStorage: tokenStorage)
    }

    var fetchNotificationsUseCase: FetchNotificationsUseCase {
        FetchNotificationsUseCase(notificationRepository: notificationRepository)
    }

    var markNotificationsReadUseCase: MarkNotificationsReadUseCase {
        MarkNotificationsReadUseCase(notificationRepository: notificationRepository)
    }

    var requestAccountUseCase: RequestAccountUseCase {
        RequestAccountUseCase(authRepository: authRepository)
    }

    var requestPasswordResetUseCase: RequestPasswordResetUseCase {
        RequestPasswordResetUseCase(authRepository: authRepository)
    }

    var fetchNotificationSettingsUseCase: FetchNotificationSettingsUseCase {
        FetchNotificationSettingsUseCase(settingsRepository: notificationSettingsRepository)
    }

    var updateNotificationSettingsUseCase: UpdateNotificationSettingsUseCase {
        UpdateNotificationSettingsUseCase(settingsRepository: notificationSettingsRepository)
    }

    var checkNotificationPermissionUseCase: CheckNotificationPermissionUseCase {
        CheckNotificationPermissionUseCase(permissionRepository: notificationPermissionRepository)
    }

    var requestNotificationPermissionUseCase: RequestNotificationPermissionUseCase {
        RequestNotificationPermissionUseCase(permissionRepository: notificationPermissionRepository)
    }

    var registerPushTokenUseCase: RegisterPushTokenUseCase {
        RegisterPushTokenUseCase(pushTokenRepository: pushTokenRepository)
    }

    var fetchDashboardHomeUseCase: FetchDashboardHomeUseCase {
        FetchDashboardHomeUseCase(dashboardRepository: dashboardRepository)
    }

    var fetchMembersUseCase: FetchMembersUseCase {
        FetchMembersUseCase(memberRepository: memberRepository)
    }

    var fetchMemberDetailUseCase: FetchMemberDetailUseCase {
        FetchMemberDetailUseCase(memberRepository: memberRepository)
    }

    var fetchOrganizationUseCase: FetchOrganizationUseCase {
        FetchOrganizationUseCase(memberRepository: memberRepository)
    }

    var fetchFinanceOverviewUseCase: FetchFinanceOverviewUseCase {
        FetchFinanceOverviewUseCase(financeRepository: financeRepository)
    }

    var fetchContractLedgerUseCase: FetchContractLedgerUseCase {
        FetchContractLedgerUseCase(financeRepository: financeRepository)
    }

    var fetchContractDetailUseCase: FetchContractDetailUseCase {
        FetchContractDetailUseCase(financeRepository: financeRepository)
    }

    var fetchMonthlyFlowsUseCase: FetchMonthlyFlowsUseCase {
        FetchMonthlyFlowsUseCase(financeRepository: financeRepository)
    }

    var fetchProjectAmountsUseCase: FetchProjectAmountsUseCase {
        FetchProjectAmountsUseCase(financeRepository: financeRepository)
    }

    var fetchApprovalBoxUseCase: FetchApprovalBoxUseCase {
        FetchApprovalBoxUseCase(approvalRepository: approvalRepository)
    }

    var fetchApprovalDetailUseCase: FetchApprovalDetailUseCase {
        FetchApprovalDetailUseCase(approvalRepository: approvalRepository)
    }

    var decideApprovalUseCase: DecideApprovalUseCase {
        DecideApprovalUseCase(approvalRepository: approvalRepository)
    }

    var addApprovalCommentUseCase: AddApprovalCommentUseCase {
        AddApprovalCommentUseCase(approvalRepository: approvalRepository)
    }

    var withdrawApprovalUseCase: WithdrawApprovalUseCase {
        WithdrawApprovalUseCase(approvalRepository: approvalRepository)
    }

    var submitDocumentUseCase: SubmitDocumentUseCase {
        SubmitDocumentUseCase(approvalRepository: approvalRepository)
    }

    var fetchLibraryUseCase: FetchLibraryUseCase {
        FetchLibraryUseCase(libraryRepository: libraryRepository)
    }

    var searchLibraryUseCase: SearchLibraryUseCase {
        SearchLibraryUseCase(libraryRepository: libraryRepository)
    }

    var recentSearchUseCase: RecentSearchUseCase {
        RecentSearchUseCase(recentSearchRepository: recentSearchRepository)
    }

    var fetchWorkspaceHomeUseCase: FetchWorkspaceHomeUseCase {
        FetchWorkspaceHomeUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchJoinedProjectsUseCase: FetchJoinedProjectsUseCase {
        FetchJoinedProjectsUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchMyDocumentsUseCase: FetchMyDocumentsUseCase {
        FetchMyDocumentsUseCase(workspaceRepository: workspaceRepository)
    }

    var deleteDraftUseCase: DeleteDraftUseCase {
        DeleteDraftUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchSchedulesUseCase: FetchSchedulesUseCase {
        FetchSchedulesUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchScheduleDetailUseCase: FetchScheduleDetailUseCase {
        FetchScheduleDetailUseCase(workspaceRepository: workspaceRepository)
    }

    var respondScheduleUseCase: RespondScheduleUseCase {
        RespondScheduleUseCase(workspaceRepository: workspaceRepository)
    }

    var updateRemindersUseCase: UpdateRemindersUseCase {
        UpdateRemindersUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchActivitySummaryUseCase: FetchActivitySummaryUseCase {
        FetchActivitySummaryUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchMyPostsUseCase: FetchMyPostsUseCase {
        FetchMyPostsUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchMyProposalsUseCase: FetchMyProposalsUseCase {
        FetchMyProposalsUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchProfileUseCase: FetchProfileUseCase {
        FetchProfileUseCase(workspaceRepository: workspaceRepository)
    }

    var changePasswordUseCase: ChangePasswordUseCase {
        ChangePasswordUseCase(workspaceRepository: workspaceRepository)
    }

    var updateProfileUseCase: UpdateProfileUseCase {
        UpdateProfileUseCase(workspaceRepository: workspaceRepository)
    }

    var fetchProjectsUseCase: FetchProjectsUseCase {
        FetchProjectsUseCase(projectRepository: projectRepository)
    }

    var fetchProjectDetailUseCase: FetchProjectDetailUseCase {
        FetchProjectDetailUseCase(projectRepository: projectRepository)
    }

    var fetchProjectTimelineUseCase: FetchProjectTimelineUseCase {
        FetchProjectTimelineUseCase(projectRepository: projectRepository)
    }

    var fetchRecruitmentUseCase: FetchRecruitmentUseCase {
        FetchRecruitmentUseCase(projectRepository: projectRepository)
    }

    var applyProjectUseCase: ApplyProjectUseCase {
        ApplyProjectUseCase(projectRepository: projectRepository)
    }

    var fetchMyApplicationsUseCase: FetchMyApplicationsUseCase {
        FetchMyApplicationsUseCase(projectRepository: projectRepository)
    }

    var cancelApplicationUseCase: CancelApplicationUseCase {
        CancelApplicationUseCase(projectRepository: projectRepository)
    }

    var fetchApplicantsUseCase: FetchApplicantsUseCase {
        FetchApplicantsUseCase(projectRepository: projectRepository)
    }

    var decideApplicantUseCase: DecideApplicantUseCase {
        DecideApplicantUseCase(projectRepository: projectRepository)
    }

    var fetchBoardUseCase: FetchBoardUseCase {
        FetchBoardUseCase(boardRepository: boardRepository, workspaceRepository: workspaceRepository)
    }

    var fetchPostsUseCase: FetchPostsUseCase {
        FetchPostsUseCase(boardRepository: boardRepository)
    }

    var searchBoardUseCase: SearchBoardUseCase {
        SearchBoardUseCase(boardRepository: boardRepository)
    }

    var fetchPostDetailUseCase: FetchPostDetailUseCase {
        FetchPostDetailUseCase(boardRepository: boardRepository)
    }

    var togglePostLikeUseCase: TogglePostLikeUseCase {
        TogglePostLikeUseCase(boardRepository: boardRepository)
    }

    var reportPostUseCase: ReportPostUseCase {
        ReportPostUseCase(boardRepository: boardRepository)
    }

    var deletePostUseCase: DeletePostUseCase {
        DeletePostUseCase(boardRepository: boardRepository)
    }

    var managePostCommentUseCase: ManagePostCommentUseCase {
        ManagePostCommentUseCase(boardRepository: boardRepository)
    }

    var pinPostUseCase: PinPostUseCase {
        PinPostUseCase(boardRepository: boardRepository)
    }

    var createPostUseCase: CreatePostUseCase {
        CreatePostUseCase(boardRepository: boardRepository, postDraftRepository: postDraftRepository)
    }

    var updatePostUseCase: UpdatePostUseCase {
        UpdatePostUseCase(boardRepository: boardRepository)
    }

    var postDraftUseCase: PostDraftUseCase {
        PostDraftUseCase(postDraftRepository: postDraftRepository)
    }

    var createCommentUseCase: CreateCommentUseCase {
        CreateCommentUseCase(boardRepository: boardRepository)
    }

    var fetchNoticesUseCase: FetchNoticesUseCase {
        FetchNoticesUseCase(noticeRepository: noticeRepository)
    }

    var fetchNoticeDetailUseCase: FetchNoticeDetailUseCase {
        FetchNoticeDetailUseCase(noticeRepository: noticeRepository)
    }

    var acknowledgeNoticeUseCase: AcknowledgeNoticeUseCase {
        AcknowledgeNoticeUseCase(noticeRepository: noticeRepository)
    }

    var publishNoticeUseCase: PublishNoticeUseCase {
        PublishNoticeUseCase(noticeRepository: noticeRepository)
    }

    var fetchMyInquiriesUseCase: FetchMyInquiriesUseCase {
        FetchMyInquiriesUseCase(inquiryRepository: inquiryRepository)
    }

    var fetchInquiryDetailUseCase: FetchInquiryDetailUseCase {
        FetchInquiryDetailUseCase(inquiryRepository: inquiryRepository)
    }

    var resolveInquiryUseCase: ResolveInquiryUseCase {
        ResolveInquiryUseCase(inquiryRepository: inquiryRepository)
    }

    var submitInquiryUseCase: SubmitInquiryUseCase {
        SubmitInquiryUseCase(inquiryRepository: inquiryRepository)
    }

    var fetchInquiryInboxUseCase: FetchInquiryInboxUseCase {
        FetchInquiryInboxUseCase(inquiryRepository: inquiryRepository)
    }

    var fetchInquiryReviewUseCase: FetchInquiryReviewUseCase {
        FetchInquiryReviewUseCase(inquiryRepository: inquiryRepository)
    }

    var assignInquiryUseCase: AssignInquiryUseCase {
        AssignInquiryUseCase(inquiryRepository: inquiryRepository)
    }

    var replyInquiryUseCase: ReplyInquiryUseCase {
        ReplyInquiryUseCase(inquiryRepository: inquiryRepository)
    }

    var fetchProposalsUseCase: FetchProposalsUseCase {
        FetchProposalsUseCase(proposalRepository: proposalRepository)
    }

    var fetchProposalDetailUseCase: FetchProposalDetailUseCase {
        FetchProposalDetailUseCase(proposalRepository: proposalRepository)
    }

    var toggleProposalRecommendUseCase: ToggleProposalRecommendUseCase {
        ToggleProposalRecommendUseCase(proposalRepository: proposalRepository)
    }

    var addProposalCommentUseCase: AddProposalCommentUseCase {
        AddProposalCommentUseCase(proposalRepository: proposalRepository)
    }

    var manageProposalUseCase: ManageProposalUseCase {
        ManageProposalUseCase(proposalRepository: proposalRepository)
    }

    var createProposalUseCase: CreateProposalUseCase {
        CreateProposalUseCase(proposalRepository: proposalRepository, proposalDraftRepository: proposalDraftRepository)
    }

    var proposalDraftUseCase: ProposalDraftUseCase {
        ProposalDraftUseCase(proposalDraftRepository: proposalDraftRepository)
    }

    var boardRecentSearchUseCase: RecentSearchUseCase {
        RecentSearchUseCase(recentSearchRepository: boardRecentSearchRepository)
    }

    var fetchRulesUseCase: FetchRulesUseCase {
        FetchRulesUseCase(ruleRepository: ruleRepository)
    }

    var fetchRuleDetailUseCase: FetchRuleDetailUseCase {
        FetchRuleDetailUseCase(ruleRepository: ruleRepository)
    }

    var acknowledgeRuleUseCase: AcknowledgeRuleUseCase {
        AcknowledgeRuleUseCase(ruleRepository: ruleRepository)
    }

    var fetchTodosUseCase: FetchTodosUseCase {
        FetchTodosUseCase(workspaceRepository: workspaceRepository)
    }

    var toggleTodoUseCase: ToggleTodoUseCase {
        ToggleTodoUseCase(workspaceRepository: workspaceRepository)
    }

    var addTodoUseCase: AddTodoUseCase {
        AddTodoUseCase(workspaceRepository: workspaceRepository)
    }
}

@MainActor
extension DIContainer {
    func makeAppSession() -> AppSession {
        let session = AppSession(restoreSessionUseCase: restoreSessionUseCase, logoutUseCase: logoutUseCase)
        // 리프레시 토큰까지 만료되면 로그인 화면으로
        apiClient.setSessionExpiredHandler { [weak session] in
            Task { @MainActor in session?.expire() }
        }
        return session
    }

    func makeLoginViewModel() -> LoginViewModel {
        LoginViewModel(loginUseCase: loginUseCase)
    }

    func makePasswordResetViewModel() -> PasswordResetViewModel {
        PasswordResetViewModel(requestPasswordResetUseCase: requestPasswordResetUseCase)
    }

    func makeAccountRequestViewModel() -> AccountRequestViewModel {
        AccountRequestViewModel(requestAccountUseCase: requestAccountUseCase)
    }

    func makeNotificationCenterViewModel() -> NotificationCenterViewModel {
        NotificationCenterViewModel(
            fetchNotificationsUseCase: fetchNotificationsUseCase,
            markNotificationsReadUseCase: markNotificationsReadUseCase
        )
    }

    func makeNotificationSettingsViewModel() -> NotificationSettingsViewModel {
        NotificationSettingsViewModel(
            fetchSettingsUseCase: fetchNotificationSettingsUseCase,
            updateSettingsUseCase: updateNotificationSettingsUseCase,
            checkPermissionUseCase: checkNotificationPermissionUseCase
        )
    }

    func makeNotificationPermissionViewModel() -> NotificationPermissionViewModel {
        NotificationPermissionViewModel(
            fetchSettingsUseCase: fetchNotificationSettingsUseCase,
            updateSettingsUseCase: updateNotificationSettingsUseCase,
            requestPermissionUseCase: requestNotificationPermissionUseCase
        )
    }

    func makeNotificationTroubleshootViewModel() -> NotificationTroubleshootViewModel {
        NotificationTroubleshootViewModel(
            fetchSettingsUseCase: fetchNotificationSettingsUseCase,
            checkPermissionUseCase: checkNotificationPermissionUseCase
        )
    }

    func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(
            fetchDashboardHomeUseCase: fetchDashboardHomeUseCase,
            fetchDailyIncomeUseCase: FetchDailyIncomeUseCase(financeRepository: financeRepository)
        )
    }

    func makeMemberDirectoryViewModel() -> MemberDirectoryViewModel {
        MemberDirectoryViewModel(
            fetchMembersUseCase: fetchMembersUseCase,
            fetchOrganizationUseCase: fetchOrganizationUseCase
        )
    }

    func makeMemberDetailViewModel(memberId: String) -> MemberDetailViewModel {
        MemberDetailViewModel(memberId: memberId, fetchMemberDetailUseCase: fetchMemberDetailUseCase)
    }

    func makeFinanceViewModel(user: AuthUser) -> FinanceViewModel {
        FinanceViewModel(user: user, fetchFinanceOverviewUseCase: fetchFinanceOverviewUseCase)
    }

    func makeContractLedgerViewModel(year: Int) -> ContractLedgerViewModel {
        ContractLedgerViewModel(year: year, fetchContractLedgerUseCase: fetchContractLedgerUseCase)
    }

    func makeContractDetailViewModel(contractId: Int) -> ContractDetailViewModel {
        ContractDetailViewModel(contractId: contractId, fetchContractDetailUseCase: fetchContractDetailUseCase)
    }

    func makeContractInfoComposeViewModel(user: AuthUser, detail: ContractDetail) -> ContractInfoComposeViewModel {
        ContractInfoComposeViewModel(
            user: user,
            detail: detail,
            saveContractInfoUseCase: SaveContractInfoUseCase(contractInfoRepository: ContractInfoRepositoryImpl(client: apiClient))
        )
    }

    func makeReceiptComposeViewModel(user: AuthUser, editing contract: FinanceContract? = nil) -> ReceiptComposeViewModel {
        ReceiptComposeViewModel(user: user, editing: contract, saveReceiptUseCase: SaveReceiptUseCase(financeRepository: financeRepository))
    }

    func makeMonthlyFlowViewModel(endMonth: Date) -> MonthlyFlowViewModel {
        MonthlyFlowViewModel(endMonth: endMonth, fetchMonthlyFlowsUseCase: fetchMonthlyFlowsUseCase)
    }

    func makeFinanceCompositionViewModel(month: Date) -> FinanceCompositionViewModel {
        FinanceCompositionViewModel(month: month, fetchFinanceOverviewUseCase: fetchFinanceOverviewUseCase)
    }

    func makeFinanceAccessViewModel(user: AuthUser, year: Int = Calendar.current.component(.year, from: Date())) -> FinanceAccessViewModel {
        FinanceAccessViewModel(year: year, user: user, fetchContractLedgerUseCase: fetchContractLedgerUseCase)
    }

    func makeProjectAmountsViewModel(year: Int, user: AuthUser) -> ProjectAmountsViewModel {
        ProjectAmountsViewModel(year: year, user: user, fetchProjectAmountsUseCase: fetchProjectAmountsUseCase)
    }

    func makeApprovalListViewModel() -> ApprovalListViewModel {
        ApprovalListViewModel(fetchApprovalBoxUseCase: fetchApprovalBoxUseCase)
    }

    func makeApprovalDetailViewModel(documentId: Int, user: AuthUser? = nil) -> ApprovalDetailViewModel {
        ApprovalDetailViewModel(
            documentId: documentId,
            fetchApprovalDetailUseCase: fetchApprovalDetailUseCase,
            decideApprovalUseCase: decideApprovalUseCase,
            addApprovalCommentUseCase: addApprovalCommentUseCase,
            withdrawApprovalUseCase: withdrawApprovalUseCase,
            attachmentDownloader: makeAttachmentDownloadViewModel(),
            user: user,
            fetchPayoutsUseCase: FetchPayoutsUseCase(payoutRepository: payoutRepository)
        )
    }

    // MARK: Founder 지급 요청

    func makePayoutListViewModel(user: AuthUser) -> PayoutListViewModel {
        PayoutListViewModel(user: user, fetchPayoutsUseCase: FetchPayoutsUseCase(payoutRepository: payoutRepository))
    }

    func makePayoutDetailViewModel(payoutId: String, user: AuthUser) -> PayoutDetailViewModel {
        PayoutDetailViewModel(
            payoutId: payoutId,
            user: user,
            fetchPayoutsUseCase: FetchPayoutsUseCase(payoutRepository: payoutRepository),
            managePayoutUseCase: ManagePayoutUseCase(payoutRepository: payoutRepository),
            attachmentDownloader: makeAttachmentDownloadViewModel(),
            uploadFileUseCase: UploadFileUseCase(uploadRepository: uploadRepository)
        )
    }

    func makePayoutComposeViewModel(approval: ApprovalDetail) -> PayoutComposeViewModel {
        PayoutComposeViewModel(
            approval: approval,
            managePayoutUseCase: ManagePayoutUseCase(payoutRepository: payoutRepository),
            uploadFileUseCase: UploadFileUseCase(uploadRepository: uploadRepository)
        )
    }

    func makeAttachmentDownloadViewModel() -> AttachmentDownloadViewModel {
        AttachmentDownloadViewModel(downloadAttachmentUseCase: DownloadAttachmentUseCase(uploadRepository: uploadRepository))
    }

    func makeExpenseRequestViewModel() -> ExpenseRequestViewModel {
        ExpenseRequestViewModel(submitDocumentUseCase: submitDocumentUseCase, fetchProjectsUseCase: fetchProjectsUseCase)
    }

    func makeStaffingRequestViewModel() -> StaffingRequestViewModel {
        StaffingRequestViewModel(submitDocumentUseCase: submitDocumentUseCase, fetchProjectsUseCase: fetchProjectsUseCase)
    }

    func makeProjectApprovalViewModel() -> ProjectApprovalViewModel {
        ProjectApprovalViewModel(submitDocumentUseCase: submitDocumentUseCase)
    }

    func makeRequestFormViewModel(kind: RequestFormKind, initialTitle: String = "") -> RequestFormViewModel {
        RequestFormViewModel(kind: kind, submitDocumentUseCase: submitDocumentUseCase, initialTitle: initialTitle)
    }

    func makeLibraryViewModel() -> LibraryViewModel {
        LibraryViewModel(fetchLibraryUseCase: fetchLibraryUseCase)
    }

    func makeLibrarySearchViewModel() -> LibrarySearchViewModel {
        LibrarySearchViewModel(searchLibraryUseCase: searchLibraryUseCase, recentSearchUseCase: recentSearchUseCase)
    }

    func makeTemplateDetailViewModel(templateId: String) -> TemplateDetailViewModel {
        TemplateDetailViewModel(
            templateId: templateId,
            fetchTemplateUseCase: FetchLibraryTemplateUseCase(libraryRepository: libraryRepository),
            attachmentDownloader: makeAttachmentDownloadViewModel()
        )
    }

    func makeWorkspaceHomeViewModel(user: AuthUser) -> WorkspaceHomeViewModel {
        WorkspaceHomeViewModel(user: user, fetchWorkspaceHomeUseCase: fetchWorkspaceHomeUseCase)
    }

    func makeTodoListViewModel(userName: String) -> TodoListViewModel {
        TodoListViewModel(
            userName: userName,
            fetchTodosUseCase: fetchTodosUseCase,
            toggleTodoUseCase: toggleTodoUseCase,
            addTodoUseCase: addTodoUseCase
        )
    }

    func makeWorkspaceMenuViewModel(user: AuthUser) -> WorkspaceMenuViewModel {
        WorkspaceMenuViewModel(
            user: user,
            fetchApprovalBoxUseCase: fetchApprovalBoxUseCase,
            fetchWorkspaceHomeUseCase: fetchWorkspaceHomeUseCase
        )
    }

    func makeWorkspaceProjectsViewModel() -> WorkspaceProjectsViewModel {
        WorkspaceProjectsViewModel(fetchJoinedProjectsUseCase: fetchJoinedProjectsUseCase)
    }

    func makeWorkspaceProjectListViewModel() -> WorkspaceProjectListViewModel {
        WorkspaceProjectListViewModel(fetchProjectsUseCase: fetchProjectsUseCase)
    }

    func makeMyDocumentsViewModel() -> MyDocumentsViewModel {
        MyDocumentsViewModel(fetchMyDocumentsUseCase: fetchMyDocumentsUseCase)
    }

    func makeDraftDocumentsViewModel() -> DraftDocumentsViewModel {
        DraftDocumentsViewModel(fetchMyDocumentsUseCase: fetchMyDocumentsUseCase, deleteDraftUseCase: deleteDraftUseCase)
    }

    func makeScheduleComposeViewModel(user: AuthUser, date: Date = Date(), editing detail: ScheduleEventDetail? = nil) -> ScheduleComposeViewModel {
        ScheduleComposeViewModel(
            user: user,
            createScheduleUseCase: CreateScheduleUseCase(workspaceRepository: workspaceRepository),
            updateScheduleUseCase: UpdateScheduleUseCase(workspaceRepository: workspaceRepository),
            date: date,
            editing: detail
        )
    }

    func makeScheduleCalendarViewModel(user: AuthUser? = nil) -> ScheduleCalendarViewModel {
        ScheduleCalendarViewModel(
            fetchSchedulesUseCase: fetchSchedulesUseCase,
            respondScheduleUseCase: respondScheduleUseCase,
            canAddSchedule: user?.can(.manageEvents) == true
        )
    }

    func makeScheduleDetailViewModel(scheduleId: Int, user: AuthUser? = nil) -> ScheduleDetailViewModel {
        ScheduleDetailViewModel(
            scheduleId: scheduleId,
            fetchScheduleDetailUseCase: fetchScheduleDetailUseCase,
            respondScheduleUseCase: respondScheduleUseCase,
            updateRemindersUseCase: updateRemindersUseCase,
            deleteScheduleUseCase: DeleteScheduleUseCase(workspaceRepository: workspaceRepository),
            user: user
        )
    }

    func makeActivitySummaryViewModel() -> ActivitySummaryViewModel {
        ActivitySummaryViewModel(fetchActivitySummaryUseCase: fetchActivitySummaryUseCase)
    }

    func makeMyPostsViewModel(userName: String) -> MyPostsViewModel {
        MyPostsViewModel(userName: userName, fetchMyPostsUseCase: fetchMyPostsUseCase)
    }

    func makeMyProposalsViewModel(userName: String) -> MyProposalsViewModel {
        MyProposalsViewModel(userName: userName, fetchMyProposalsUseCase: fetchMyProposalsUseCase)
    }

    func makeProfileEditViewModel() -> ProfileEditViewModel {
        ProfileEditViewModel(fetchProfileUseCase: fetchProfileUseCase, updateProfileUseCase: updateProfileUseCase)
    }

    func makePasswordChangeViewModel() -> PasswordChangeViewModel {
        PasswordChangeViewModel(changePasswordUseCase: changePasswordUseCase)
    }

    func makePermissionsViewModel(user: AuthUser) -> PermissionsViewModel {
        PermissionsViewModel(user: user, fetchProfileUseCase: fetchProfileUseCase)
    }

    func makeIntegratedSearchViewModel() -> IntegratedSearchViewModel {
        IntegratedSearchViewModel(searchAllUseCase: SearchAllUseCase(searchRepository: searchRepository))
    }

    func makeProjectListViewModel() -> ProjectListViewModel {
        ProjectListViewModel(fetchProjectsUseCase: fetchProjectsUseCase, fetchProfileUseCase: fetchProfileUseCase)
    }

    func makeProjectComposeViewModel(user: AuthUser, editing project: ProjectSummary? = nil) -> ProjectComposeViewModel {
        ProjectComposeViewModel(user: user, saveProjectUseCase: SaveProjectUseCase(projectRepository: projectRepository), editing: project)
    }

    func makeProjectOpeningsViewModel(projectId: String, user: AuthUser) -> ProjectOpeningsViewModel {
        ProjectOpeningsViewModel(
            projectId: projectId,
            user: user,
            fetchProjectDetailUseCase: fetchProjectDetailUseCase,
            updateProjectOpeningsUseCase: UpdateProjectOpeningsUseCase(projectRepository: projectRepository)
        )
    }

    func makeProjectDetailViewModel(projectId: String) -> ProjectDetailViewModel {
        ProjectDetailViewModel(projectId: projectId, fetchProjectDetailUseCase: fetchProjectDetailUseCase)
    }

    func makeProjectTimelineViewModel(projectId: String) -> ProjectTimelineViewModel {
        ProjectTimelineViewModel(projectId: projectId, fetchProjectTimelineUseCase: fetchProjectTimelineUseCase)
    }

    func makeRecruitmentViewModel(projectId: String) -> RecruitmentViewModel {
        RecruitmentViewModel(
            projectId: projectId,
            fetchRecruitmentUseCase: fetchRecruitmentUseCase,
            applyProjectUseCase: applyProjectUseCase
        )
    }

    func makeMyApplicationsViewModel() -> MyApplicationsViewModel {
        MyApplicationsViewModel(
            fetchMyApplicationsUseCase: fetchMyApplicationsUseCase,
            cancelApplicationUseCase: cancelApplicationUseCase
        )
    }

    func makeApplicantReviewViewModel(projectId: String) -> ApplicantReviewViewModel {
        ApplicantReviewViewModel(
            projectId: projectId,
            fetchApplicantsUseCase: fetchApplicantsUseCase,
            decideApplicantUseCase: decideApplicantUseCase
        )
    }

    func makeRuleListViewModel() -> RuleListViewModel {
        RuleListViewModel(fetchRulesUseCase: fetchRulesUseCase)
    }

    func makeRuleDetailViewModel(ruleId: String) -> RuleDetailViewModel {
        RuleDetailViewModel(
            ruleId: ruleId,
            fetchRuleDetailUseCase: fetchRuleDetailUseCase,
            acknowledgeRuleUseCase: acknowledgeRuleUseCase,
            attachDocumentFileUseCase: AttachDocumentFileUseCase(
                uploadFileUseCase: UploadFileUseCase(uploadRepository: uploadRepository),
                ruleRepository: ruleRepository
            ),
            attachmentDownloader: makeAttachmentDownloadViewModel()
        )
    }

    func makeFinanceSettingsViewModel(user: AuthUser) -> FinanceSettingsViewModel {
        let repository = FinanceSettingsRepositoryImpl(client: apiClient)
        return FinanceSettingsViewModel(
            user: user,
            fetchFinanceSettingsUseCase: FetchFinanceSettingsUseCase(financeSettingsRepository: repository),
            saveFinanceSettingsUseCase: SaveFinanceSettingsUseCase(financeSettingsRepository: repository)
        )
    }

    func makeBankImportViewModel(user: AuthUser) -> BankImportViewModel {
        BankImportViewModel(
            user: user,
            fetchBankImportsUseCase: FetchBankImportsUseCase(bankImportRepository: bankImportRepository),
            reviewBankImportUseCase: ReviewBankImportUseCase(bankImportRepository: bankImportRepository),
            commitBankImportsUseCase: CommitBankImportsUseCase(bankImportRepository: bankImportRepository),
            fetchBankAccountUseCase: FetchBankAccountUseCase(bankImportRepository: bankImportRepository),
            syncBankTransactionsUseCase: SyncBankTransactionsUseCase(bankImportRepository: bankImportRepository)
        )
    }

    func makeRuleComposeViewModel(user: AuthUser, editing detail: RuleDetail? = nil) -> RuleComposeViewModel {
        RuleComposeViewModel(user: user, saveRuleUseCase: SaveRuleUseCase(ruleRepository: ruleRepository), editing: detail)
    }

    func makeBoardViewModel() -> BoardViewModel {
        BoardViewModel(fetchBoardUseCase: fetchBoardUseCase, fetchPostsUseCase: fetchPostsUseCase)
    }

    func makeBoardSearchViewModel() -> BoardSearchViewModel {
        BoardSearchViewModel(searchBoardUseCase: searchBoardUseCase, recentSearchUseCase: boardRecentSearchUseCase)
    }

    /// `canModerate` — Admin 이면 고정 · 남의 댓글 지우기를 보여줘요.
    func makePostDetailViewModel(postId: Int, canModerate: Bool = false) -> PostDetailViewModel {
        PostDetailViewModel(
            postId: postId,
            canModerate: canModerate,
            fetchPostDetailUseCase: fetchPostDetailUseCase,
            togglePostLikeUseCase: togglePostLikeUseCase,
            reportPostUseCase: reportPostUseCase,
            deletePostUseCase: deletePostUseCase,
            managePostCommentUseCase: managePostCommentUseCase,
            pinPostUseCase: pinPostUseCase,
            attachmentDownloader: makeAttachmentDownloadViewModel()
        )
    }

    func makePostComposeViewModel(editing: PostDetail? = nil) -> PostComposeViewModel {
        PostComposeViewModel(
            createPostUseCase: createPostUseCase,
            postDraftUseCase: postDraftUseCase,
            updatePostUseCase: updatePostUseCase,
            editing: editing
        )
    }

    func makeCommentComposeViewModel(postId: Int, userName: String) -> CommentComposeViewModel {
        CommentComposeViewModel(
            postId: postId,
            userName: userName,
            fetchPostDetailUseCase: fetchPostDetailUseCase,
            createCommentUseCase: createCommentUseCase
        )
    }

    func makeNoticeListViewModel(user: AuthUser) -> NoticeListViewModel {
        NoticeListViewModel(canPublish: user.can(.publishNotice), fetchNoticesUseCase: fetchNoticesUseCase)
    }

    func makeNoticeDetailViewModel(noticeId: Int, user: AuthUser? = nil) -> NoticeDetailViewModel {
        NoticeDetailViewModel(
            noticeId: noticeId,
            fetchNoticeDetailUseCase: fetchNoticeDetailUseCase,
            acknowledgeNoticeUseCase: acknowledgeNoticeUseCase,
            fetchNoticeUnconfirmedUseCase: FetchNoticeUnconfirmedUseCase(noticeRepository: noticeRepository),
            deleteNoticeUseCase: DeleteNoticeUseCase(noticeRepository: noticeRepository),
            user: user,
            attachmentDownloader: makeAttachmentDownloadViewModel()
        )
    }

    func makeNoticeComposeViewModel(user: AuthUser, editing: NoticeDetail? = nil) -> NoticeComposeViewModel {
        NoticeComposeViewModel(
            user: user,
            publishNoticeUseCase: publishNoticeUseCase,
            updateNoticeUseCase: UpdateNoticeUseCase(noticeRepository: noticeRepository),
            editing: editing
        )
    }

    func makeMyInquiriesViewModel() -> MyInquiriesViewModel {
        MyInquiriesViewModel(fetchMyInquiriesUseCase: fetchMyInquiriesUseCase)
    }

    func makeInquiryDetailViewModel(inquiryId: Int) -> InquiryDetailViewModel {
        InquiryDetailViewModel(
            inquiryId: inquiryId,
            fetchInquiryDetailUseCase: fetchInquiryDetailUseCase,
            resolveInquiryUseCase: resolveInquiryUseCase
        )
    }

    func makeInquiryComposeViewModel(context: InquiryComposeContext) -> InquiryComposeViewModel {
        InquiryComposeViewModel(context: context, submitInquiryUseCase: submitInquiryUseCase)
    }

    func makeInquiryInboxViewModel(user: AuthUser) -> InquiryInboxViewModel {
        InquiryInboxViewModel(user: user, fetchInquiryInboxUseCase: fetchInquiryInboxUseCase)
    }

    func makeInquiryReviewViewModel(inquiryId: Int, user: AuthUser) -> InquiryReviewViewModel {
        InquiryReviewViewModel(
            inquiryId: inquiryId,
            user: user,
            fetchInquiryReviewUseCase: fetchInquiryReviewUseCase,
            fetchInquiryInboxUseCase: fetchInquiryInboxUseCase,
            assignInquiryUseCase: assignInquiryUseCase,
            replyInquiryUseCase: replyInquiryUseCase,
            fetchRulesUseCase: fetchRulesUseCase
        )
    }

    func makeFinancePermissionViewModel(user: AuthUser) -> FinancePermissionViewModel {
        FinancePermissionViewModel(
            user: user,
            fetchFinancePermissionsUseCase: FetchFinancePermissionsUseCase(financePermissionRepository: financePermissionRepository),
            changeFinancePermissionUseCase: ChangeFinancePermissionUseCase(financePermissionRepository: financePermissionRepository)
        )
    }

    func makeMemberAdminViewModel(user: AuthUser) -> MemberAdminViewModel {
        MemberAdminViewModel(
            user: user,
            useCase: MemberAdminUseCase(repository: memberAdminRepository),
            fetchDepartmentsUseCase: FetchDepartmentsUseCase(repository: DepartmentRepositoryImpl(client: apiClient))
        )
    }

    func makeSignupRequestListViewModel(user: AuthUser) -> SignupRequestListViewModel {
        SignupRequestListViewModel(
            user: user,
            fetchSignupRequestsUseCase: FetchSignupRequestsUseCase(signupRequestRepository: signupRequestRepository),
            approveSignupRequestUseCase: ApproveSignupRequestUseCase(signupRequestRepository: signupRequestRepository),
            rejectSignupRequestUseCase: RejectSignupRequestUseCase(signupRequestRepository: signupRequestRepository),
            fetchLinkableMembersUseCase: FetchLinkableMembersUseCase(memberRepository: memberRepository)
        )
    }

    func makeReportListViewModel(user: AuthUser) -> ReportListViewModel {
        ReportListViewModel(
            user: user,
            fetchReportsUseCase: FetchReportsUseCase(boardRepository: boardRepository),
            decideReportUseCase: DecideReportUseCase(boardRepository: boardRepository)
        )
    }

    func makeProposalListViewModel() -> ProposalListViewModel {
        ProposalListViewModel(fetchProposalsUseCase: fetchProposalsUseCase)
    }

    func makeProposalDetailViewModel(proposalId: Int, user: AuthUser? = nil) -> ProposalDetailViewModel {
        ProposalDetailViewModel(
            proposalId: proposalId,
            fetchProposalDetailUseCase: fetchProposalDetailUseCase,
            toggleProposalRecommendUseCase: toggleProposalRecommendUseCase,
            addProposalCommentUseCase: addProposalCommentUseCase,
            user: user,
            fetchProfileUseCase: fetchProfileUseCase,
            manageProposalUseCase: manageProposalUseCase,
            editProposalUseCase: EditProposalUseCase(proposalRepository: proposalRepository)
        )
    }

    func makeProposalComposeViewModel() -> ProposalComposeViewModel {
        ProposalComposeViewModel(createProposalUseCase: createProposalUseCase, proposalDraftUseCase: proposalDraftUseCase)
    }
}
