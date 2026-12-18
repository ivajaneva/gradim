import '../../models/defect.dart';
import 'status_badge.dart';

/// Texts and colors of defect severities and statuses, the same on every
/// screen (#25). Colors are from screen 12.
extension DefectSeverityLabel on DefectSeverity {
  String get label => switch (this) {
    DefectSeverity.low => 'Low',
    DefectSeverity.medium => 'Medium',
    DefectSeverity.high => 'High',
    DefectSeverity.critical => 'Critical',
  };

  BadgeTone get tone => switch (this) {
    DefectSeverity.low => BadgeTone.gray,
    DefectSeverity.medium => BadgeTone.yellow,
    DefectSeverity.high => BadgeTone.orange,
    DefectSeverity.critical => BadgeTone.red,
  };
}

extension DefectStatusLabel on DefectStatus {
  String get label => switch (this) {
    DefectStatus.open => 'Open',
    DefectStatus.reported => 'Reported',
    DefectStatus.inRepair => 'In repair',
    DefectStatus.resolved => 'Resolved',
  };

  BadgeTone get tone => switch (this) {
    DefectStatus.open => BadgeTone.red,
    DefectStatus.reported => BadgeTone.purple,
    DefectStatus.inRepair => BadgeTone.orange,
    DefectStatus.resolved => BadgeTone.green,
  };
}
