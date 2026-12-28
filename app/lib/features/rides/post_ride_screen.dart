import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../profile/my_profile.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../driver/commission_repository.dart';
import '../driver/fuel.dart';
import '../driver/fuel_fields.dart';
import '../driver/plate.dart';
import 'map_picker.dart';
import 'money.dart';
import 'ride_repository.dart';

/// The driver's cars and the minimum notice, loaded when the screen opens.
final postRideSetupProvider = FutureProvider.autoDispose<PostRideSetup>(
  (ref) => ref.watch(rideRepositoryProvider).loadSetup(),
);

/// The date and time pickers. A provider so widget tests can answer them directly.
typedef DatePick = Future<DateTime?> Function(BuildContext context, {required DateTime initial, required DateTime first, required DateTime last});
typedef TimePick = Future<TimeOfDay?> Function(BuildContext context, {required TimeOfDay initial});

final dateTimePickersProvider = Provider<({DatePick date, TimePick time})>((ref) => (
      date: (context, {required initial, required first, required last}) =>
          showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last),
      time: (context, {required initial}) => showTimePicker(
            context: context,
            initialTime: initial,
            builder: (context, child) =>
                MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
          ),
    ));

/// "Post a ride": where, when, car and seats, and the fuel sharing.
/// All amounts shown come from the server (fuel_quote); the app only displays them.
class PostRideScreen extends ConsumerWidget {
  const PostRideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final setup = ref.watch(postRideSetupProvider);
    return setup.when(
      loading: () => KabScreen(title: l10n.postRide, children: const [Center(child: CircularProgressIndicator())]),
      error: (_, _) => KabScreen(
        title: l10n.postRide,
        children: [
          Text(l10n.errorGeneric),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(onPressed: () => ref.invalidate(postRideSetupProvider), child: Text(l10n.tryAgain)),
          ),
        ],
      ),
      data: (setup) => setup.cars.isEmpty
          ? KabScreen(title: l10n.postRide, children: [Text(l10n.noCar)])
          : _PostRideForm(setup: setup),
    );
  }
}

class _PostRideForm extends ConsumerStatefulWidget {
  const _PostRideForm({required this.setup});

  final PostRideSetup setup;

  @override
  ConsumerState<_PostRideForm> createState() => _PostRideFormState();
}

class _PostRideFormState extends ConsumerState<_PostRideForm> {
  final _pickupLabel = TextEditingController();
  final _dropoffLabel = TextEditingController();

  GeoPoint? _pickup;
  GeoPoint? _dropoff;
  DateTime? _date; // a Kigali calendar day
  TimeOfDay? _time; // Kigali wall-clock time
  bool _womenOnly = false; // only shown to women drivers
  bool _approveRiders = false; // riders send a request the driver accepts
  bool _repeat = false; // false: once on _date; true: every week on _days
  Set<int> _days = {1, 2, 3, 4, 5}; // 1 = Monday ... 7 = Sunday; weekdays to start with
  late DriverCar _car = widget.setup.cars.first;
  late int _seats = _car.passengerSeats;

  FuelQuote? _quote; // from the server, for the chosen places and car
  bool _quoteLoading = false;
  bool _quoteFailed = false;
  int _quoteRequest = 0; // ignore answers to older requests

  bool _triedToPost = false;
  bool _posting = false;
  String? _postError;

  @override
  void dispose() {
    _pickupLabel.dispose();
    _dropoffLabel.dispose();
    super.dispose();
  }

  // --- Fuel cost ---------------------------------------------------------------------

  Future<void> _loadQuote() async {
    final pickup = _pickup, dropoff = _dropoff;
    if (pickup == null || dropoff == null) return;
    final request = ++_quoteRequest;
    setState(() {
      _quoteLoading = true;
      _quoteFailed = false;
    });
    try {
      final quote = await ref.read(rideRepositoryProvider).quote(pickup, dropoff, carId: _car.id);
      if (!mounted || request != _quoteRequest) return;
      setState(() {
        _quote = quote;
        _quoteLoading = false;
      });
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted || request != _quoteRequest) return;
      setState(() {
        _quoteLoading = false;
        _quoteFailed = true;
      });
    }
  }

  // --- Picking -----------------------------------------------------------------------

  Future<void> _pickPlace({required bool pickup}) async {
    FocusScope.of(context).unfocus();
    final l10n = context.l10n;
    final picked = await ref.read(placePickerProvider)(
      context,
      title: pickup ? l10n.pickupPlace : l10n.destinationPlace,
      start: (pickup ? _pickup : _dropoff) ?? (pickup ? _dropoff : _pickup),
    );
    if (!mounted) return;
    // Coming back, Flutter gives focus back to the last text field; keep the keyboard closed.
    FocusManager.instance.primaryFocus?.unfocus();
    if (picked == null) return;
    final point = picked.point;
    // A place found by search brings its name; it fills the name box only if that is still empty.
    final label = pickup ? _pickupLabel : _dropoffLabel;
    if (picked.name != null && label.text.trim().isEmpty) label.text = picked.name!;
    setState(() {
      if (pickup) {
        _pickup = point;
      } else {
        _dropoff = point;
      }
      _quote = null; // a new trip needs a new quote
    });
    await _loadQuote();
  }

  // Closing a picker gives focus back to the field that had it, which reopens the keyboard.
  // Taking focus off the field itself (not just the screen) leaves nothing to give back.
  void _closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _pickDate() async {
    _closeKeyboard();
    final today = nowInKigali();
    final first = DateTime(today.year, today.month, today.day);
    final picked = await ref.read(dateTimePickersProvider).date(
      context,
      initial: _date ?? first,
      first: first,
      last: first.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    _closeKeyboard();
    final later = nowInKigali().add(Duration(minutes: widget.setup.minNoticeMinutes + 15));
    final picked = await ref.read(dateTimePickersProvider).time(
      context,
      initial: _time ?? TimeOfDay(hour: later.hour, minute: later.minute - later.minute % 5),
    );
    if (picked != null) setState(() => _time = picked);
  }

  DateTime? get _departure =>
      _date == null || _time == null ? null : kigaliToUtc(_date!, _time!.hour, _time!.minute);

  // --- Checking and posting ------------------------------------------------------------

  String? _placeError(GeoPoint? point, TextEditingController label) {
    final l10n = context.l10n;
    if (point == null) return l10n.placeRequired;
    final name = label.text.trim();
    if (name.length < 2) return l10n.placeNameRequired;
    return null;
  }

  String? get _tooCloseError =>
      _quote != null && _quote!.tooShort ? context.l10n.placesTooClose : null;

  String? get _whenError {
    final l10n = context.l10n;
    if (_repeat) {
      // Trips too soon are skipped by the database; it starts with the next one.
      if (_days.isEmpty) return l10n.daysRequired;
      if (_time == null) return l10n.timeRequired;
      return null;
    }
    final departure = _departure;
    if (departure == null) return l10n.whenRequired;
    final earliest = DateTime.now().add(Duration(minutes: widget.setup.minNoticeMinutes));
    if (departure.isBefore(earliest)) return l10n.departureTooSoon(widget.setup.minNoticeMinutes);
    return null;
  }

  bool get _formOk =>
      _placeError(_pickup, _pickupLabel) == null &&
      _placeError(_dropoff, _dropoffLabel) == null &&
      _tooCloseError == null &&
      _whenError == null &&
      _quote != null;

  Future<void> _post() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _triedToPost = true;
      _postError = null;
    });
    if (!_formOk) return;

    final l10n = context.l10n;
    setState(() => _posting = true);
    try {
      final rides = ref.read(rideRepositoryProvider);
      final String done;
      if (_repeat) {
        final made = await rides.postSeries(SeriesDraft(
          carId: _car.id,
          pickup: _pickup!,
          pickupLabel: _pickupLabel.text,
          dropoff: _dropoff!,
          dropoffLabel: _dropoffLabel.text,
          days: _days,
          hour: _time!.hour,
          minute: _time!.minute,
          seats: _seats,
          womenOnly: _womenOnly,
          approveRiders: _approveRiders,
        ));
        done = l10n.seriesSaved(made);
      } else {
        await rides.post(RideDraft(
          carId: _car.id,
          pickup: _pickup!,
          pickupLabel: _pickupLabel.text,
          dropoff: _dropoff!,
          dropoffLabel: _dropoffLabel.text,
          departureAt: _departure!,
          seats: _seats,
          womenOnly: _womenOnly,
          approveRiders: _approveRiders,
        ));
        done = l10n.ridePosted;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      context.pop();
    } catch (error) {
      if (!mounted) return;
      final owed = owedFromError(error);
      setState(
        () => _postError = owed != null
            ? l10n.commissionBlocked(formatRwf(owed))
            : _explain(l10n, postRideProblem(error)),
      );
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  String _explain(AppLocalizations l10n, PostRideProblem problem) => switch (problem) {
        PostRideProblem.tooClose => l10n.placesTooClose,
        PostRideProblem.tooSoon => l10n.departureTooSoon(widget.setup.minNoticeMinutes),
        PostRideProblem.tooManySeats => l10n.tooManySeats(_car.passengerSeats),
        PostRideProblem.fewerThanBooked => l10n.errorCouldNotSave, // only when editing a ride
        PostRideProblem.notApproved => l10n.notApprovedDriver,
        PostRideProblem.other => l10n.errorCouldNotSave,
      };

  // --- Screen ------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final show = _triedToPost; // show problems only after the first "Post ride"

    Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(title, style: theme.textTheme.titleMedium),
        );

    return KabScreen(
      scrollKey: const Key('post-ride-form'),
      title: l10n.postRide,
      // The error lines sit right above the button, where the driver is looking.
      mainButton: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_triedToPost && !_formOk && _postError == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(l10n.checkMarkedItems, key: const Key('form-has-errors'), style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (_postError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_postError!, key: const Key('post-error'), style: TextStyle(color: theme.colorScheme.error)),
            ),
          FilledButton(
            key: const Key('post-ride-button'),
            onPressed: _posting ? null : _post,
            child: _posting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.postRideButton),
          ),
        ],
      ),
      children: [
        // The first heading sits right under the title, so no extra space above it.
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(l10n.whereSection, style: theme.textTheme.titleMedium),
        ),
        _PlaceInput(
          keyName: 'pickup',
          title: l10n.pickupPlace,
          chosen: _pickup != null,
          label: _pickupLabel,
          error: show ? _placeError(_pickup, _pickupLabel) : null,
          onPick: () => _pickPlace(pickup: true),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 16),
        _PlaceInput(
          keyName: 'dropoff',
          title: l10n.destinationPlace,
          chosen: _dropoff != null,
          label: _dropoffLabel,
          error: show ? _placeError(_dropoff, _dropoffLabel) : null,
          onPick: () => _pickPlace(pickup: false),
          onChanged: () => setState(() {}),
        ),
        if (_tooCloseError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_tooCloseError!, key: const Key('too-close'), style: TextStyle(color: theme.colorScheme.error)),
          ),

        section(l10n.whenSection),
        SegmentedButton<bool>(
          key: const Key('repeat-choice'),
          segments: [
            ButtonSegment(value: false, label: Text(l10n.repeatOnce)),
            ButtonSegment(value: true, label: Text(l10n.repeatWeekly)),
          ],
          selected: {_repeat},
          onSelectionChanged: (choice) => setState(() => _repeat = choice.first),
        ),
        const SizedBox(height: 12),
        if (_repeat) ...[
          WeekdayChips(days: _days, onChanged: (days) => setState(() => _days = days)),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            if (!_repeat) ...[
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('date-button'),
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(_date == null
                      ? l10n.chooseDate
                      : formatKigaliDate(kigaliToUtc(_date!, 12, 0))),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('time-button'),
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(_time == null
                    ? l10n.chooseTime
                    : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}'),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            show && _whenError != null
                ? _whenError!
                : _repeat
                    ? l10n.repeatNote
                    : l10n.kigaliTimeNote(widget.setup.minNoticeMinutes),
            key: const Key('when-note'),
            style: theme.textTheme.bodySmall?.copyWith(color: show && _whenError != null ? theme.colorScheme.error : null),
          ),
        ),

        section(l10n.carAndSeats),
        if (widget.setup.cars.length == 1)
          Text('${formatPlate(_car.plate)} · ${_car.makeModel}', style: theme.textTheme.bodyLarge)
        else
          DropdownButton<DriverCar>(
            key: const Key('car-dropdown'),
            isExpanded: true,
            value: _car,
            items: [
              for (final car in widget.setup.cars)
                DropdownMenuItem(value: car, child: Text('${formatPlate(car.plate)} · ${car.makeModel}')),
            ],
            onChanged: (car) {
              setState(() {
                _car = car!;
                _seats = _seats.clamp(1, car.passengerSeats);
                _quote = null; // another car uses another amount of fuel
              });
              _loadQuote();
            },
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text(l10n.seatsOffered)),
            IconButton.outlined(
              key: const Key('ride-seats-minus'),
              onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 40,
              child: Text('$_seats', key: const Key('ride-seats-value'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            ),
            IconButton.outlined(
              key: const Key('ride-seats-plus'),
              onPressed: _seats < _car.passengerSeats ? () => setState(() => _seats++) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),

        // Women-only rides: only a woman driver may offer one (the database checks too).
        if (ref.watch(myProfileProvider).value?.isFemale ?? false)
          SwitchListTile(
            key: const Key('women-only-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.womenOnlySwitch),
            subtitle: Text(l10n.womenOnlySwitchNote),
            value: _womenOnly,
            onChanged: (value) => setState(() => _womenOnly = value),
          ),

        // Approving riders: off by default, so reserving is instant.
        SwitchListTile(
          key: const Key('approve-riders-switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.approveRidersSwitch),
          subtitle: Text(l10n.approveRidersNote),
          value: _approveRiders,
          onChanged: (value) => setState(() => _approveRiders = value),
        ),

        section(l10n.fuelSection),
        _fuelBlock(context),
      ],
    );
  }

  /// Lets the driver correct their car's fuel type and fuel use, then asks for a new quote.
  Future<void> _changeFuel() async {
    _closeKeyboard();
    final fuel = await showModalBottomSheet<FuelDetails>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FuelSheet(initial: _car.fuel),
    );
    if (fuel == null || fuel == _car.fuel || !mounted) return;
    try {
      await ref.read(rideRepositoryProvider).updateCarFuel(_car.id, fuel);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.errorCouldNotSave)));
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _car = _car.withFuel(fuel);
      _quote = null;
    });
    await _loadQuote();
  }

  Widget _fuelBlock(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final quote = _quote;
    final fuelName = switch (_car.fuel.type) { FuelType.petrol => l10n.petrol, FuelType.diesel => l10n.diesel };

    final carLine = Row(
      children: [
        Expanded(
          child: Text(
            l10n.fuelCarLine(fuelName, FuelDetails.formatLitres(_car.fuel.litresPer100km)),
            key: const Key('fuel-car-line'),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        TextButton(key: const Key('change-fuel'), onPressed: _changeFuel, child: Text(l10n.changeFuel)),
      ],
    );

    if (_pickup == null || _dropoff == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          carLine,
          Text(l10n.fuelAfterPlaces, key: const Key('fuel-waiting'), style: theme.textTheme.bodyMedium),
        ],
      );
    }
    if (quote == null) {
      if (_quoteFailed) {
        return Row(
          children: [
            Expanded(child: Text(l10n.errorGeneric)),
            TextButton(onPressed: _loadQuote, child: Text(l10n.tryAgain)),
          ],
        );
      }
      return const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()));
    }

    final km = (quote.distanceM / 1000).toStringAsFixed(1);
    return Opacity(
      opacity: _quoteLoading ? 0.4 : 1, // being recalculated
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The fuel share is the biggest number on the screen (project guide).
          Text(l10n.fuelShareFull(_seats), style: muted),
          Text(
            formatRwf(quote.shareWith(_seats)),
            key: const Key('fuel-share'),
            style: theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.secondary),
          ),
          const SizedBox(height: 4),
          Text(l10n.fuelTripLine(formatRwf(quote.fuelCost), km), key: const Key('fuel-cost'), style: theme.textTheme.bodyMedium),
          carLine,
          const SizedBox(height: 8),
          Text(l10n.perSeatTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          for (var n = 1; n <= _seats; n++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.ridersCount(n))),
                  Text(formatRwf(quote.shareWith(n)), key: Key('share-$n'), style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(quote.driverShares ? l10n.fuelExplainShared : l10n.fuelExplainRiders, style: muted),
        ],
      ),
    );
  }
}

/// The bottom sheet for changing the car's fuel details.
class _FuelSheet extends StatefulWidget {
  const _FuelSheet({required this.initial});

  final FuelDetails initial;

  @override
  State<_FuelSheet> createState() => _FuelSheetState();
}

class _FuelSheetState extends State<_FuelSheet> {
  late FuelDetails? _fuel = widget.initial;
  bool _tried = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      // Above the keyboard while typing the litres.
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.carFuelTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            FuelFields(initial: widget.initial, showErrors: _tried, onChanged: (f) => setState(() => _fuel = f)),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('save-fuel'),
              onPressed: () {
                if (_fuel == null) {
                  setState(() => _tried = true);
                  return;
                }
                Navigator.of(context).pop(_fuel);
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// Monday to Sunday, each on or off. At least one must stay on (the screen says so if not).
class WeekdayChips extends StatelessWidget {
  const WeekdayChips({super.key, required this.days, required this.onChanged});

  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final names = context.l10n.weekdaysShort.split(','); // Monday first
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var day = 1; day <= 7; day++)
          FilterChip(
            key: Key('day-$day'),
            label: Text(names[day - 1].trim()),
            selected: days.contains(day),
            onSelected: (on) => onChanged(on ? ({...days, day}) : (days.toSet()..remove(day))),
          ),
      ],
    );
  }
}

/// "Pickup" or "Destination": the map button and the place's name.
class _PlaceInput extends StatelessWidget {
  const _PlaceInput({
    required this.keyName,
    required this.title,
    required this.chosen,
    required this.label,
    required this.error,
    required this.onPick,
    required this.onChanged,
  });

  final String keyName;
  final String title;
  final bool chosen;
  final TextEditingController label;
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(chosen ? Icons.location_on_outlined : Icons.location_off_outlined,
                color: chosen ? theme.colorScheme.primary : theme.colorScheme.outline),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(chosen ? l10n.placeChosen : l10n.placeNotChosen, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            // Flexible: with large text the button's words wrap instead of
            // pushing the row off the screen.
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: Key('$keyName-map-button'),
                  onPressed: onPick,
                  child: Text(chosen ? l10n.changePlace : l10n.chooseOnMap, textAlign: TextAlign.end),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          key: Key('$keyName-label'),
          controller: label,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            labelText: l10n.placeName,
            hintText: l10n.placeNameHint,
            errorText: error,
            border: const OutlineInputBorder(),
            counterText: '',
          ),
        ),
      ],
    );
  }
}
