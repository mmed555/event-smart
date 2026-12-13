import 'event.dart';
import 'json.dart';
import 'vendor.dart';

/// The five search slots the AI assistant fills (AI-02: Category, Location,
/// Date, Budget, Format): domain, city, budget, date, format.
const aiSlotKeys = ['domain', 'city', 'budget', 'date', 'format'];

/// App slot key <-> the web's `AISlots` field.
const _apiSlot = {'domain': 'category', 'city': 'city', 'budget': 'budgetMax', 'date': 'dateRange', 'format': 'format'};

/// The app's slots as `AISlots` (`currentSlots` of `POST /ai/chat`).
Map<String, dynamic> slotsToApi(Map<String, String> slots) => {
      for (final e in slots.entries)
        if (_apiSlot.containsKey(e.key)) _apiSlot[e.key]!: e.key == 'budget' ? (int.tryParse(e.value) ?? e.value) : e.value,
    };

Map<String, String> slotsFromApi(Map<String, dynamic> j) {
  final out = <String, String>{};
  for (final e in _apiSlot.entries) {
    final v = j[e.value] ?? j[e.key];
    if (v != null && '$v'.isNotEmpty) out[e.key] = '$v';
  }
  return out;
}

class ChatMessage {
  const ChatMessage({required this.fromUser, required this.text, this.events = const [], this.vendors = const []});
  final bool fromUser;
  final String text;
  final List<EventItem> events;
  final List<VendorListing> vendors;

  Map<String, dynamic> toJson() => {'role': fromUser ? 'user' : 'assistant', 'content': text};
}

/// One reply of the assistant. The server knows the user's role from the JWT
/// and answers accordingly: events for attendees, vendors for organizers,
/// RFQ/price help for vendors, queue summaries for the Super Admin.
class AiReply {
  const AiReply({
    required this.text,
    this.slots = const {},
    this.events = const [],
    this.vendors = const [],
    this.suggestedEventIds = const [],
  });

  final String text;
  final Map<String, String> slots;
  final List<EventItem> events;
  final List<VendorListing> vendors;

  /// Web `AIChatResponsePayload.suggestedEventIds`: events the app still has
  /// to load when the reply carries ids only.
  final List<String> suggestedEventIds;

  AiReply withEvents(List<EventItem> loaded) =>
      AiReply(text: text, slots: slots, events: loaded, vendors: vendors, suggestedEventIds: suggestedEventIds);

  /// Web `AIChatResponsePayload`: `{ reply, extractedSlots, suggestedEventIds }`.
  factory AiReply.fromJson(Map<String, dynamic> j) => AiReply(
        text: str(j, ['reply', 'message']),
        slots: slotsFromApi(obj(j, ['extractedSlots', 'slots'])),
        events: objList(j, ['events']).map(EventItem.fromJson).toList(),
        vendors: objList(j, ['vendors']).map(VendorListing.fromJson).toList(),
        suggestedEventIds: strList(j, ['suggestedEventIds']),
      );
}
