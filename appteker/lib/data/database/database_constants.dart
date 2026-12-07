class DatabaseConstants {
  static const int schemaVersion = 3;
  static const String databaseName = 'aheeapp.db';

  // Tables
  static const String tablePatients = 'patients';
  static const String tableTreatmentPlans = 'treatment_plans';
  static const String tableTreatments = 'treatments';
  static const String tableUsers = 'users';
  static const String tableWathaiqiDocuments = 'wathaiqi_documents';

  // Common Columns
  static const String colId = 'id';
  static const String colCreatedAt = 'created_at';
  static const String colUpdatedAt = 'updated_at';
  static const String colNotes = 'notes';

  // Users Columns
  static const String colIdentifier = 'identifier';
  static const String colPasswordHash = 'password_hash';
  static const String colPasswordSalt = 'password_salt';
  static const String colRole = 'role';

  // Patients Columns
  static const String colFullName = 'full_name';
  static const String colPhone = 'phone';
  static const String colGender = 'gender';
  static const String colDateOfBirth = 'date_of_birth';
  static const String colAddress = 'address';

  // TreatmentPlans Columns
  static const String colPatientId = 'patient_id';
  static const String colTitle = 'title';
  static const String colDescription = 'description';
  static const String colPlanStartDate = 'start_date';
  static const String colPlanEndDate = 'end_date';

  // Treatments Columns
  static const String colPlanId = 'plan_id';
  static const String colName = 'name';
  static const String colDosage = 'dosage';
  static const String colFrequency = 'frequency';
  static const String colTreatmentStartDate = 'start_date';
  static const String colDuration = 'duration';
  static const String colDurationUnit = 'duration_unit';
  static const String colStatus = 'status';
  static const String colLastDispensedAt = 'last_dispensed_at';

  // Wathaiqi Documents Columns
  static const String colUserId = 'user_id';
  static const String colCategory = 'category';
  static const String colHolder = 'holder';
  static const String colDocumentNumber = 'document_number';
  static const String colIssuer = 'issuer';
  static const String colExpiryDate = 'expiry_date';
  static const String colReminderDays = 'reminder_days';
  static const String colEstimatedCost = 'estimated_cost';
  static const String colLatePenalty = 'late_penalty';
  static const String colRenewalUrl = 'renewal_url';
  static const String colRecurrence = 'recurrence';
  static const String colChecklistJson = 'checklist_json';
  static const String colHistoryJson = 'history_json';
}
