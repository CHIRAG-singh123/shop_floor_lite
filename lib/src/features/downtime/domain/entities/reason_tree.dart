import 'package:equatable/equatable.dart';

class ReasonTree extends Equatable {
  final String code;
  final String label;
  final List<ReasonTree> children;

  const ReasonTree({
    required this.code,
    required this.label,
    this.children = const [],
  });

  @override
  List<Object?> get props => [code, label, children];
}
