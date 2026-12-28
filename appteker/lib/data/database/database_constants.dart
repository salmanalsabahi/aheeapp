class DatabaseConstants {
  static const int schemaVersion = 7;
  static const String databaseName = 'aheeapp.db';

  // Tables
  static const String tablePatients = 'patients';
  static const String tableTreatmentPlans = 'treatment_plans';
  static const String tableTreatments = 'treatments';
  static const String tableUsers = 'users';
  static const String tableWathaiqiDocuments = 'wathaiqi_documents';
  static const String tablePharmacyDrugs = 'pharmacy_drugs';
  static const String tablePharmacyDispenses = 'pharmacy_dispenses';
  static const String tablePharmacyRepDrops = 'pharmacy_rep_drops';
  static const String tableTimeTasks = 'time_tasks';
  static const String tableTimeFocusStats = 'time_focus_stats';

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
  static const String colAttachmentPath = 'attachment_path';

  // Pharmacist Columns
  static const String colTradeName = 'trade_name';
  static const String colGenericName = 'generic_name';
  static const String colBatchNumber = 'batch_number';
  static const String colStockCount = 'stock_count';
  static const String colMinStockAlert = 'min_stock_alert';
  static const String colRequiresPrescription = 'requires_prescription';
  static const String colSupplier = 'supplier';
  static const String colPatientName = 'patient_name';
  static const String colDrugName = 'drug_name';
  static const String colDosageInstruction = 'dosage_instruction';
  static const String colDurationDays = 'duration_days';
  static const String colDispensedAt = 'dispensed_at';
  static const String colPharmacyName = 'pharmacy_name';
  static const String colPharmacyPhone = 'pharmacy_phone';
  static const String colDeliveredQty = 'delivered_qty';
  static const String colBonusQty = 'bonus_qty';
  static const String colSoldQty = 'sold_qty';
  static const String colReturnedQty = 'returned_qty';
  static const String colUnitPrice = 'unit_price';
  static const String colPaidAmount = 'paid_amount';
  static const String colDroppedAt = 'dropped_at';

  // Time Management Columns
  static const String colScheduledTime = 'scheduled_time';
  static const String colDurationMinutes = 'duration_minutes';
  static const String colPriority = 'priority';
  static const String colIsDone = 'is_done';
  static const String colStatsDate = 'stats_date';
  static const String colCompletedSessions = 'completed_sessions';
  static const String colFocusedMinutes = 'focused_minutes';
}
