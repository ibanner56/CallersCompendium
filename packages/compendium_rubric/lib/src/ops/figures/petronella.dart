part of '../operation.dart';

/// `petronella` — all four dancers move to the right around the hands four, one
/// place unless [places] says more, or to the left when [direction] does
/// (`docs/taxonomy.md`).
///
/// Mechanically identical to `circle` the same way and as far, so it is
/// expressed as exactly that rather than duplicating the ring arithmetic.
///
/// The optional balance lead-in has no end-state effect, matching `swing`'s
/// `prefix: balance`.
final class Petronella extends Operation {
  const Petronella({
    this.balance = true,
    this.places = 1,
    this.direction = CircleDirection.right,
  });

  /// Whether the figure is danced with a balance lead-in. No end-state effect.
  final bool balance;

  /// How many places round the ring everyone moves (taxonomy v41).
  final int places;

  /// Which way everyone moves (taxonomy v41): each dancer to their own right
  /// or left, facing in, which is the way a circle of that name turns.
  final CircleDirection direction;

  /// The equivalent ring figure this delegates to.
  Circle get _asCircle => Circle(turn: direction, places: places);

  @override
  String get name => 'petronella';

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      _asCircle.perform(formation);

  @override
  bool operator ==(Object other) =>
      other is Petronella &&
      other.balance == balance &&
      other.places == places &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(name, balance, places, direction);

  @override
  String toString() =>
      'petronella(${direction.key}, $places, balance: $balance)';
}
