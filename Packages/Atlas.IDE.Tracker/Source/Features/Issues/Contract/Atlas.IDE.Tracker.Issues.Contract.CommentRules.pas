/// <summary>Vertrag des Kommentarfelds: Werttypen und die Regeln (Vorschläge, Textbausteine, Vorschau, Tasten,
/// Bearbeiten).</summary>
/// <remarks>
/// Kommentarfeld von Atlas (#1278, #3093): Werttypen und die Regeln, die das Feld in Hosting über
/// IAtlasCommentRules aus dem Feature bekommt (Vorschläge, Textbausteine, Markdown-Vorschau, Tasten,
/// Bearbeiten).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.CommentRules;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist;

type
{$SCOPEDENUMS ON}
  /// <summary>None: kein Vorschlag; Mention: "@…"; Issue: "#…" bzw. "ATL-…".</summary>
  TAtlasCommentTriggerKind = (None, Mention, Issue);
{$SCOPEDENUMS OFF}

  /// <summary>Getipptes Wort, zu dem die Liste Vorschläge zeigt.</summary>
  TAtlasCommentTrigger = record
    Kind: TAtlasCommentTriggerKind;
    /// <summary>Zeichen vor dem Wort (wie SelStart eines Memos, ab 0), einschließlich "@" bzw. "#".</summary>
    Start: Integer;
    /// <summary>Länge des Worts bis zur Schreibmarke.</summary>
    Length: Integer;
    /// <summary>Mention: Text nach "@" ("an"); Issue: das Wort ("#42", "ATL-Speicher").</summary>
    Text: string;
    /// <summary>Issue: Anfrage wie in der Befehlspalette (Key, Text oder Recent).</summary>
    Query: TAtlasIssueSearchQuery;
    /// <summary>Kein Auslöser an der Schreibmarke.</summary>
    class function None: TAtlasCommentTrigger; static;
    /// <summary>Gleiche Art und gleicher Text (ohne Groß-/Kleinschreibung).</summary>
    function SameAs(const AOther: TAtlasCommentTrigger): Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was eine Taste im Feld auslöst.</summary>
  TAtlasCommentKey = (None, Send, Cancel, Up, Down, PageUp, PageDown, Accept, CloseList, Snippets, Bold, Italic,
    Code, LeaveWord);
{$SCOPEDENUMS OFF}

  /// <summary>Feste Größen des Kommentarfelds.</summary>
  TAtlasCommentEdit = record
  public const
    /// <summary>Höchstens so viele Einträge in der Vorschlagsliste.</summary>
    cMaxSuggestions = 8;
    cBoldMarker = '**';
    cItalicMarker = '_';
  end;

  /// <summary>Entscheidungen des Kommentarfelds (Internals); wer das Feld anlegt, setzt sie.</summary>
  IAtlasCommentRules = interface
    ['{B5DE8193-8F06-44A7-A930-4A9C961DAF51}']
    /// <summary>Auslöser an der Schreibmarke ACaret für den Tracker ATarget.</summary>
    function Trigger(const AText: string; ACaret: Integer; const ATarget: TAtlasTrackerTarget): TAtlasCommentTrigger;
    /// <summary>Wort von ATrigger durch AValue ersetzen; ACaret: neue Schreibmarke.</summary>
    function Replace(const AText: string; const ATrigger: TAtlasCommentTrigger; const AValue: string;
      out ACaret: Integer): string;
    /// <summary>Auswahl durch AValue ersetzen; ACaret dahinter.</summary>
    function Insert(const AText: string; ASelStart, ASelLength: Integer; const AValue: string;
      out ACaret: Integer): string;
    /// <summary>Text des Felds mit dem Entwurf ADraft als eigenem Absatz dahinter (#3336); unverändert, wenn er
    /// schon darin steht.</summary>
    function WithDraft(const AText, ADraft: string): string;
    /// <summary>AMarker um die Auswahl setzen bzw. entfernen; AStart/ALength: neue Auswahl.</summary>
    function ToggleInline(const AText: string; ASelStart, ASelLength: Integer; const AMarker: string;
      out AStart, ALength: Integer): string;
    /// <summary>Auswahl als Code-Block; AStart/ALength: der Code im Block.</summary>
    function CodeBlock(const AText: string; ASelStart, ASelLength: Integer; out AStart, ALength: Integer): string;
    /// <summary>Was eine Erwähnung einfügt.</summary>
    function MentionText(const AUser: TAtlasTrackerUser): string;
    /// <summary>Zeile der Vorschlagsliste für einen Benutzer bzw. ein Issue.</summary>
    function UserRow(const AUser: TAtlasTrackerUser): string;
    /// <summary>Zeile der Vorschlagsliste für das Issue AIssue.</summary>
    function IssueRow(const AIssue: TAtlasTrackerIssue): string;
    /// <summary>Platzhalter eines Textbausteins ersetzen.</summary>
    function Expand(const AText: string; const AValues: TAtlasCommentValues): string;
    /// <summary>Markdown für die Vorschau zerlegen.</summary>
    function Segments(const AText: string): TArray<TAtlasMarkdownSegment>;
    /// <summary>Was die Taste im Feld bewirkt; AListShown: Vorschlagsliste offen.</summary>
    function KeyAction(AKey: Word; AShift: TShiftState; AEnhanced, AListShown: Boolean): TAtlasCommentKey;
    /// <summary>Das Zeichen der Taste darf nicht ins Feld.</summary>
    function KeySwallows(AAction: TAtlasCommentKey): Boolean;
  end;

implementation

class function TAtlasCommentTrigger.None: TAtlasCommentTrigger;
begin
  Result.Kind := TAtlasCommentTriggerKind.None;
  Result.Start := 0;
  Result.Length := 0;
  Result.Text := '';
  Result.Query := TAtlasIssueSearchQuery.None;
end;

function TAtlasCommentTrigger.SameAs(const AOther: TAtlasCommentTrigger): Boolean;
begin
  Result := (Kind = AOther.Kind) and SameText(Text, AOther.Text);
end;

end.
