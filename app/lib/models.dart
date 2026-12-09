class DeviceStatus {
  const DeviceStatus({
    required this.running,
    required this.remainingSec,
    required this.durationSec,
    this.lastSeen,
  });

  final bool running;
  final int remainingSec;
  final int durationSec;
  final int? lastSeen; // ms since epoch

  factory DeviceStatus.fromJson(Map<String, dynamic>? json) {
    final j = json ?? const <String, dynamic>{};
    return DeviceStatus(
      running: j['running'] == true,
      remainingSec: (j['remainingSec'] as num?)?.toInt() ?? 0,
      durationSec: (j['durationSec'] as num?)?.toInt() ?? 300,
      lastSeen: (j['lastSeen'] as num?)?.toInt(),
    );
  }

  bool get online {
    final ls = lastSeen;
    if (ls == null) return false;
    return DateTime.now().millisecondsSinceEpoch - ls < 30000;
  }
}

class ScheduleSlot {
  const ScheduleSlot({
    required this.id,
    required this.time,
    required this.durationSec,
    required this.enabled,
  });

  final String id;
  final String time; // "HH:mm"
  final int durationSec;
  final bool enabled;

  factory ScheduleSlot.fromJson(String id, Map<String, dynamic> json) {
    return ScheduleSlot(
      id: id,
      time: (json['time'] as String?) ?? '00:00',
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 300,
      enabled: json['enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'time': time,
        'durationSec': durationSec,
        'enabled': enabled,
      };
}

class Device {
  Device({
    required this.id,
    required this.name,
    required this.status,
    required this.schedule,
  });

  final String id;
  final String name;
  final DeviceStatus status;
  final Map<String, ScheduleSlot> schedule;

  factory Device.fromJson(String id, Map<String, dynamic> json) {
    final schedule = <String, ScheduleSlot>{};
    final rawSchedule = json['schedule'];
    if (rawSchedule is Map) {
      rawSchedule.forEach((key, value) {
        if (value is Map) {
          schedule['$key'] = ScheduleSlot.fromJson(
              '$key', value.cast<String, dynamic>());
        }
      });
    }
    final rawStatus = json['status'];
    return Device(
      id: id,
      name: (json['name'] as String?) ?? id,
      status: DeviceStatus.fromJson(
          rawStatus is Map ? rawStatus.cast<String, dynamic>() : null),
      schedule: schedule,
    );
  }
}
