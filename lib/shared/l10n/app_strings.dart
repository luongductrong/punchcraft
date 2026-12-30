abstract final class AppStrings {
  // Common
  static const workLog = 'Sổ công';
  static const tasks = 'Công việc';
  static const payrollSummary = 'Tổng kết';
  static const cancel = 'Hủy';
  static const retry = 'Thử lại';
  static const save = 'Lưu';
  static const saving = 'Đang lưu…';
  static const delete = 'Xóa';
  static const add = 'Thêm';
  static const continueAction = 'Tiếp tục';
  static const confirm = 'Xác nhận';
  static const notAvailable = '—';
  static const currencyCode = 'VND';
  static const cannotOpenWorkLog = 'Không mở được sổ công trên thiết bị.';

  static String vndAmount(String formattedAmount) => '$formattedAmount đ';

  // Number input
  static const zeroDenominator = 'Mẫu số phải khác 0.';
  static const invalidNumber = 'Hãy nhập số hợp lệ.';
  static const invalidThousandsSeparator =
      'Dấu phân cách hàng nghìn không hợp lệ.';

  // Work log
  static const selectDate = 'Chọn ngày';
  static const today = 'Hôm nay';
  static const logWorkToday = 'Ghi công hôm nay';
  static const previousMonth = 'Tháng trước';
  static const nextMonth = 'Tháng sau';
  static const payrollCutoff = 'Ngày chốt lương';
  static const dateColumn = 'NGÀY';
  static const taskColumn = 'CÔNG VIỆC';
  static const quantityColumn = 'SỐ LƯỢNG';
  static const amountColumn = 'THÀNH TIỀN';
  static const dayTotalColumn = 'TỔNG NGÀY';
  static const dayTotal = 'Tổng ngày';
  static const deleteWorkEntryTitle = 'Xóa dòng công?';
  static const noWorkEntries = 'Chưa có dòng công nào';
  static const addWorkForDay = 'Thêm công việc đã làm trong ngày này.';
  static const createTaskBeforeLogging =
      'Tạo công việc ở mục Công việc để ghi công.';
  static const selectTaskBeforeSaving = 'Chọn một công việc trước khi lưu.';
  static const positiveQuantityRequired =
      'Nhập số lượng lớn hơn 0. Có thể dùng số thập phân.';
  static const addWorkEntry = 'Thêm dòng công';
  static const editWorkEntry = 'Sửa dòng công';
  static const editWorkEntryTooltip = 'Sửa';
  static const quantity = 'Số lượng';
  static const quantityExample = 'Ví dụ: 215,5';
  static const estimatedTotal = 'Tạm tính';
  static const cannotLoadWorkLog = 'Không tải được sổ công.';
  static const cannotReadWorkLog = 'Không đọc được sổ công. Hãy thử lại.';
  static const cannotReadWorkLogTasks =
      'Không đọc được danh sách công việc. Hãy thử lại.';
  static const invalidWorkQuantity = 'Số lượng phải là số thập phân dương.';
  static const taskRequiredForWorkEntry = 'Hãy chọn công việc để ghi công.';
  static const cannotApplyRates =
      'Không áp dụng được quy đổi cho ngày này. Hãy mở lại ngày để thử lại.';
  static const workTaskRemoved = 'Công việc này không còn trong danh sách.';
  static const workEntryNotFound = 'Dòng công này không còn tồn tại.';
  static const cannotSaveWorkEntry = 'Không lưu được dòng công. Hãy thử lại.';
  static const cannotDeleteWorkEntry = 'Không xoá được dòng công. Hãy thử lại.';
  static const cannotUpdateWorkEntry =
      'Không cập nhật được dòng công. Hãy thử lại.';
  static const invalidWorkConversionChain =
      'Chuỗi quy đổi phải đi từ công việc đã chọn đến VND.';
  static const confirmRates = 'Xác nhận đơn giá';
  static const numberOrFractionRequired = 'Hãy nhập số hoặc phân số hợp lệ.';
  static const backdatedConversionCycle =
      'Chuỗi quy đổi bị trỏ vòng. Hãy chọn đích khác để đến VND.';

  static String weekday(int weekday) => const [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ][weekday - 1];

  static String monthTitle(DateTime date) =>
      'Tháng ${date.month} năm ${date.year}';

  static String deleteWorkEntryPrompt(String taskName) =>
      'Xóa “$taskName” khỏi ngày này?';

  static String workEntryConversion(String rate, String target) =>
      'Quy đổi: $rate $target';

  // Tasks and conversions
  static const deleteTaskTitle = 'Xóa công việc?';
  static const taskDeleted = 'Đã xóa công việc.';
  static const noConversionTargetSelected = 'Chưa chọn';
  static const taskOptions = 'Tùy chọn công việc';
  static const editTaskMenu = 'Chỉnh sửa';
  static const addTask = 'Thêm công việc';
  static const noTasks = 'Chưa có công việc';
  static const addTaskForConversion =
      'Thêm công việc để thiết lập số lượng quy đổi.';
  static const editTask = 'Chỉnh sửa công việc';
  static const taskName = 'Tên công việc';
  static const taskNameRequired = 'Vui lòng nhập tên công việc.';
  static const unit = 'Đơn vị';
  static const unitExample = 'Ví dụ: ngày, giờ';
  static const optionalUnit = 'Có thể để trống.';
  static const conversionQuantity = 'Số lượng quy đổi';
  static const conversionQuantityExample = 'Ví dụ: 500.000 hoặc 1/8';
  static const conversionQuantityRequired = 'Vui lòng nhập số lượng quy đổi.';
  static const positiveConversionQuantityRequired =
      'Số lượng quy đổi phải lớn hơn 0.';
  static const invalidConversionQuantity =
      'Số lượng không hợp lệ. Hãy nhập số hoặc phân số.';
  static const conversionTarget = 'Quy đổi thành';
  static const cannotUpdateTask = 'Không cập nhật được công việc. Hãy thử lại.';
  static const missingTaskName = 'Hãy nhập tên công việc.';
  static const defaultConversionTarget = 'VND là đích quy đổi mặc định.';
  static const duplicateTaskName = 'Tên công việc đã được sử dụng.';
  static const taskNotFound = 'Công việc này không còn tồn tại.';
  static const cannotSaveTask = 'Không lưu được công việc. Hãy thử lại.';
  static const cannotDeleteTask = 'Không xoá được công việc. Hãy thử lại.';
  static const invalidTaskUnit =
      'Đơn vị chỉ được có một từ và không chứa khoảng trắng.';
  static const taskConversionCycle =
      'Quy đổi bị trỏ vòng. Hãy chọn một công việc đích khác.';
  static const invalidTaskConversion =
      'Mỗi công việc cần có tỷ lệ dương và quy đổi được đến VND.';
  static const missingCurrencyTarget = 'Danh sách công việc thiếu đích VND.';

  static String deleteTaskPrompt(String taskName) =>
      'Bạn có chắc muốn xóa “$taskName”?';

  static String taskInUse(String taskName) =>
      'Công việc “$taskName” đang quy đổi đến mục này.';

  static String taskConversion(String rate, String target) => '$rate → $target';

  // Payroll
  static const selectPayrollDate = 'Chọn ngày trong kỳ lương';
  static const cannotSavePayrollStart = 'Không lưu được ngày bắt đầu kỳ.';
  static const payrollPeriod = 'Kỳ lương';
  static const previousPayrollPeriod = 'Kỳ trước';
  static const nextPayrollPeriod = 'Kỳ sau';
  static const payrollStartDay = 'Ngày bắt đầu kỳ';
  static const cannotLoadPayrollSummary = 'Không tải được tổng kết kỳ lương.';
  static const totalIncome = 'Tổng thu nhập';
  static const incomeByTask = 'Theo công việc';
  static const noWorkInPayrollPeriod = 'Chưa có công trong kỳ này.';

  static String payrollDateRange(String start, String end) => '$start – $end';

  // Backup
  static const backup = 'Sao lưu';
  static const reenterBackupCode = 'Hãy nhập lại mã sao lưu của kho này.';
  static const backupData = 'Dữ liệu';
  static const backingUp = 'Đang sao lưu...';
  static const backUpNow = 'Sao lưu ngay';
  static const noConfirmedBackup = 'Chưa có lần sao lưu nào được xác nhận.';
  static const lastBackup = 'Sao lưu lần cuối';
  static const backupItemFailed = 'Đã xảy ra lỗi khi sao lưu mục này.';
  static const backupItemPending = 'Đang chờ sao lưu';
  static const connectionError = 'Lỗi kết nối';
  static const backupCodeNeedsReview = 'Cần kiểm tra mã sao lưu';
  static const checkBackupCode = 'Kiểm tra mã';
  static const noPendingBackupItems = 'Không có mục nào đang chờ sao lưu.';
  static const cannotConnectToBackup = 'Không kết nối được kho sao lưu';
  static const noBackups = 'Chưa có bản sao lưu';
  static const backupSettings = 'Cấu hình sổ công';
  static const connectBackup = 'Kết nối sao lưu';
  static const connectBackupTitle = 'Kết nối bản sao lưu';
  static const connectBackupInstructions =
      'Nhập mã để kết nối hoặc khôi phục sổ công đã sao lưu.';
  static const backupCode = 'Mã sao lưu';
  static const hideBackupCode = 'Ẩn mã';
  static const showBackupCode = 'Hiện mã';
  static const connecting = 'Đang kết nối...';
  static const connect = 'Kết nối';
  static const backupCodeRequired = 'Vui lòng nhập mã kết nối.';
  static const cannotConnectWithCode =
      'Không thể kết nối. Kiểm tra mã rồi thử lại.';
  static const replaceDataTitle = 'Thay thế dữ liệu trên thiết bị?';
  static const replaceDataWarning =
      'Dữ liệu hiện có trên thiết bị sẽ bị thay thế bằng dữ liệu trong bản sao lưu. Bạn có muốn tiếp tục không?';
  static const replaceData = 'Thay thế dữ liệu';
  static const invalidBackupData = 'Dữ liệu sao lưu không hợp lệ.';
  static const backupServerTimeout =
      'Máy chủ sao lưu phản hồi quá lâu. Hãy thử lại sau.';
  static const backupServerUnreachable =
      'Không thể kết nối đến máy chủ sao lưu. Hãy kiểm tra mạng và thử lại.';
  static const cannotSendBackupRequest =
      'Không thể gửi yêu cầu sao lưu. Hãy kiểm tra mã đã nhập.';
  static const incorrectBackupCode =
      'Mã sao lưu không đúng. Hãy kiểm tra lại mã đã nhập.';
  static const invalidBackupRequest = 'Yêu cầu sao lưu không hợp lệ.';
  static const backupRevisionMismatch =
      'Bản sao cùng phiên bản đã có nội dung khác. Hãy kiểm tra và đồng bộ lại.';
  static const staleBackupRevision =
      'Phiên bản gửi lên cũ hơn bản sao trên máy chủ.';
  static const backupConflict =
      'Dữ liệu sao lưu xung đột với phiên bản trên máy chủ.';
  static const invalidBackupItemData =
      'Dữ liệu sao lưu không hợp lệ. Hãy kiểm tra dữ liệu của mục này.';
  static const backupRateLimited =
      'Máy chủ đang nhận quá nhiều yêu cầu. Hãy thử lại sau.';
  static const backupServerBusy =
      'Máy chủ sao lưu đang bận. Dữ liệu vẫn được giữ trên thiết bị; hãy thử lại sau.';
  static const backupServerError =
      'Máy chủ sao lưu đang gặp sự cố. Dữ liệu vẫn được giữ trên thiết bị; hãy thử lại sau.';
  static const backupRequestFailed =
      'Không thể hoàn tất yêu cầu sao lưu. Hãy thử lại sau.';
  static const invalidBackupResponse =
      'Máy chủ trả về dữ liệu sao lưu không hợp lệ. Hãy thử lại sau.';
  static const backupServerNotConfigured =
      'Chưa cấu hình địa chỉ máy chủ sao lưu.';
  static const backupServerChanged =
      'Địa chỉ máy chủ khác với kho sao lưu đã liên kết.';
  static const invalidBackupCode = 'Hãy nhập mã sao lưu hợp lệ.';
  static const backupCodeForDifferentStore =
      'Mã này thuộc kho khác với kho đang liên kết trên máy.';
  static const unexpectedConfirmedBackupRevision =
      'Máy chủ xác nhận sai phiên bản sao lưu.';
  static const cannotRestoreBackup =
      'Không khôi phục được bản sao lưu. Dữ liệu trên thiết bị chưa bị thay đổi.';
  static const invalidBackupCodeOrServer =
      'Mã sao lưu hoặc địa chỉ máy chủ không hợp lệ.';
  static const invalidRestoreData =
      'Bản sao lưu có dữ liệu không hợp lệ. Dữ liệu trên thiết bị chưa bị thay đổi.';
  static const cannotPrepareBackup =
      'Không thể chuẩn bị dữ liệu sao lưu. Dữ liệu trên thiết bị vẫn được giữ nguyên.';
  static const cannotSetUpBackup = 'Không thiết lập được sao lưu. Hãy thử lại.';
  static const cannotFinishBackup = 'Không hoàn tất được sao lưu. Hãy thử lại.';
  static const cannotReadBackupStatus = 'Không đọc được trạng thái sao lưu.';

  static String backupErrorCode(String code) => 'Mã lỗi: $code';

  static String pendingBackupItems(int count) => 'Còn $count mục chờ sao lưu';

  static String failedBackupItems(int count) => 'Có $count mục báo lỗi';

  static String lastBackupAt(String dateTime) =>
      'Sao lưu lần cuối lúc $dateTime';

  static String backupItemsWithErrors(int count) =>
      '$count mục có lỗi khi sao lưu.';
}
