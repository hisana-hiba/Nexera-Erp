class Perm {
  static const queueAll = 'service.entry.read_all';
  static const entryRead = 'service.entry.read';
  static const entryCreate = 'service.entry.create';
  static const entryUpdate = 'service.entry.update';
  static const entryCancel = 'service.entry.update';
  static const assign = 'service.entry.assign';
  static const accept = 'service.job.repair';
  static const repair = 'service.job.repair';
  static const reassign = 'service.entry.assign';
  static const complaintRequest = 'service.job.repair';
  static const complaintReview = 'service.complaint_request.approve';
  static const complaintRead = 'service.complaint_request.read';
  static const spareRequest = 'service.job.repair';
  static const spareReview = 'service.spare.approve';
  static const spareRead = 'service.spare.read';
  static const spareManage = 'service.spare.manage';
  static const purchaseRequest = 'service.spare.manage';
  static const purchasePost = 'service.spare.manage';
  static const purchaseInvoiceCreate = 'purchasing.supplier_invoice.create';
  static const jobRead = 'service.job.read';
  static const jobApprove = 'service.job.approve';
  static const qcRead = 'service.qc.read';
  static const qcUpdate = 'service.qc.update';
  static const rackUpdate = 'service.job.rack';
  static const billRead = 'service.bill.read';
  static const billCreate = 'service.bill.update';
  static const billUpdate = 'service.bill.update';
  static const cashCollect = 'cash_collect.bill.collect';
  static const cashRead = 'cash_collect.bill.read';
  static const handover = 'service.bill.update';
  static const returns = 'service.return.create';
  static const returnRead = 'service.return.read';
  static const manageAll = 'all:manage';
  static const config = 'service_config.service_type.read';
  static const workflowUpdate = 'service_config.service_type.update';
  static const serviceTypeCreate = 'service_config.service_type.create';
  static const deviceModelRead = 'service_config.device_model.read';
  static const deviceModelCreate = 'service_config.device_model.create';
  static const deviceModelUpdate = 'service_config.device_model.update';
  static const deviceModelDelete = 'service_config.device_model.delete';
  static const complaintConfigRead = 'service_config.complaint.read';
  static const collectedItemConfigRead = 'service_config.collected_item.read';
  static const qcCriterionConfigRead = 'service_config.qc_criterion.read';
  static const customFieldConfigRead = 'service_config.custom_field.read';
  static const customFieldConfigCreate = 'service_config.custom_field.create';
  static const customFieldConfigUpdate = 'service_config.custom_field.update';
  static const customFieldConfigDelete = 'service_config.custom_field.delete';
  static const pricingRead = 'service_config.pricing.read';
  static const pricingUpdate = 'service_config.pricing.update';
  static const pricingDelete = 'service_config.pricing.delete';
  static const rackRead = 'service_config.rack.read';
  static const rackCreate = 'service_config.rack.create';
  static const rackConfigUpdate = 'service_config.rack.update';
  static const rackDelete = 'service_config.rack.delete';
  static const numberingRead = 'service_config.numbering.read';
  static const numberingUpdate = 'service_config.numbering.update';
  static const stickerRead = 'service_config.sticker_print.read';
  static const stickerUpdate = 'service_config.sticker_print.update';
  static const billingConfigRead = 'service_config.billing_config.read';
  static const billingConfigUpdate = 'service_config.billing_config.update';
  static const configMenu = <String>[
    deviceModelRead,
    config,
    complaintConfigRead,
    collectedItemConfigRead,
    qcCriterionConfigRead,
    customFieldConfigRead,
    pricingRead,
    rackRead,
    numberingRead,
    stickerRead,
    billingConfigRead,
  ];
  static const deviceTypeConfig = <String>[
    config,
    complaintConfigRead,
    collectedItemConfigRead,
    qcCriterionConfigRead,
    customFieldConfigRead,
  ];
  static const customerRead = 'customers.customer.read';
  static const customerCreate = 'customers.customer.create';
  static const bookingRead = 'customer_care.booking.read';
  static const bookingCreate = 'customer_care.booking.create';
  static const bookingUpdate = 'customer_care.booking.update';
  static const bookingDelete = 'customer_care.booking.delete';

  static const all = <String>[
    queueAll,
    entryRead,
    entryCreate,
    entryUpdate,
    assign,
    repair,
    complaintReview,
    spareReview,
    spareManage,
    jobRead,
    qcRead,
    qcUpdate,
    rackUpdate,
    billRead,
    billUpdate,
    cashCollect,
    returns,
    returnRead,
    config,
    workflowUpdate,
    customerRead,
    customerCreate,
    bookingRead,
    bookingCreate,
  ];

  static const technician = <String>[
    entryRead,
    entryCreate,
    repair,
    complaintRequest,
    spareRequest,
    qcRead,
    billRead,
    returns,
    customerRead,
    customerCreate,
    jobRead,
  ];
}
