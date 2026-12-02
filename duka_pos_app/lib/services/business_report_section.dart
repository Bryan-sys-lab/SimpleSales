enum BusinessReportSection {
  summary,
  daily,
  products,
  staff,
  payments,
  shifts,
  drawer,
  audit;

  static const Set<BusinessReportSection> all = <BusinessReportSection>{
    summary,
    daily,
    products,
    staff,
    payments,
    shifts,
    drawer,
    audit,
  };
}
