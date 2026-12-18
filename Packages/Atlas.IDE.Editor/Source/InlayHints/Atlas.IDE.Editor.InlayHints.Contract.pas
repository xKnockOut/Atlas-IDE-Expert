/// <summary>Vertrag der Inlay-Hints: Marken einer Zeile, Arten, Klickflächen, Speicher und Entscheidungen.</summary>
/// <remarks>
/// Vertrag der Inlay-Hints (#401, #3093): Marken einer Zeile, ihre Arten und klickbaren Flächen, dazu die
/// Entscheidungen ohne Fenster (IAtlasInlayRules), den Speicher der Marken (IAtlasInlayHintStore) und die gemerkten
/// Klickflächen (IAtlasInlayPillHits). Das Zeichnen im Editor (Atlas.IDE.Editor.InlayHints.Hosting.Editor) kennt
/// nur diesen Vertrag; die Umsetzung (Atlas.IDE.Editor.InlayHints.Providers.Rules) setzt die Komposition ein.</remarks>
unit Atlas.IDE.Editor.InlayHints.Contract;

interface

uses
  System.Classes,
  System.Types,
  Atlas.Plugin.Lsp.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Gezeichnete Blockende-Beschriftung (#620) oder Marke „braucht kein Self“ (#686) mit Ziel des
  /// Klicks.</summary>
  TAtlasInlayPillHit = record
    /// <summary>Datei der Marke.</summary>
    FileName: string;
    /// <summary>Zeile der Marke (0-basiert).</summary>
    Line: Integer;
    /// <summary>Oberste Zeile des Editors beim Zeichnen; gescrollt gilt die Fläche nicht mehr.</summary>
    TopRow: Integer;
    /// <summary>Fläche im Editor.</summary>
    Rect: TRect;
    /// <summary>Ziel des Sprungs (0-basiert).</summary>
    TargetLine: Integer;
    TargetCharacter: Integer;
    /// <summary>Marke einer Methode ohne Self: nach dem Sprung die Code-Aktionen öffnen.</summary>
    Actions: Boolean;
  end;

  /// <summary>Art einer Marke; die IDE-Schicht ordnet ihr das gezeichnete Element für .atlas zu.</summary>
  TAtlasInlayKind = (
    /// <summary>Parameternamen (#401).</summary>
    Parameters,
    /// <summary>Abgeleitete Typen (#453).</summary>
    InferredTypes,
    /// <summary>Include-Symbole (#860).</summary>
    Defines,
    /// <summary>Zeichencodes.</summary>
    Chars,
    /// <summary>„braucht kein Self“ (#686).</summary>
    Method,
    /// <summary>Blockende-Beschriftung (#620).</summary>
    BlockEnd);

  /// <summary>Eine Pille je Art mit ihren Beschriftungen.</summary>
  TAtlasInlayPillRow = record
    Kind: TAtlasInlayKind;
    Labels: TArray<string>;
  end;

  /// <summary>Marken einer Zeile: Pillen und die Blockende-Beschriftung.</summary>
  TAtlasInlayLine = record
    /// <summary>Zeile (0-basiert).</summary>
    Line: Integer;
    /// <summary>Text der Zeile im Speicher.</summary>
    Stored: string;
    TabWidth: Integer;
    Rows: TArray<TAtlasInlayPillRow>;
    ShowEnd: Boolean;
    EndText: string;
    EndLabel: string;
    EndHint: TAtlasInlayHint;
    /// <summary>Stelle der Marke „braucht kein Self“ (Ende des Kopfs, 0-basiert).</summary>
    MethodCharacter: Integer;
  end;

  /// <summary>Eingeschaltete Arten.</summary>
  TAtlasInlayKinds = set of TAtlasInlayKind;

  /// <summary>Ist die Art AKind am Text AText (Codezeile bzw. Beschriftung) in .atlas ausgeblendet (#628)?</summary>
  TAtlasInlayHiddenFunc = reference to function(AKind: TAtlasInlayKind; const AText: string): Boolean;

  /// <summary>Texte der Marken in der Sprache der IDE.</summary>
  TAtlasInlayTexts = record
    /// <summary>„braucht kein Self“ (#686).</summary>
    MethodWithoutSelf: string;
    /// <summary>Vorlage „definiert %s“ für ein Include-Symbol (#860).</summary>
    DefineFormat: string;
  end;

  {$SCOPEDENUMS OFF}

  /// <summary>Gilt die gemerkte Fläche noch (Art an, Marke noch da)?</summary>
  TAtlasInlayHitShownFunc = reference to function(const AHit: TAtlasInlayPillHit): Boolean;

  /// <summary>Gezeichnete klickbare Marken (TAtlasInlayPillHits).</summary>
  IAtlasInlayPillHits = interface
    ['{327701D6-5824-460C-A261-D4B05085FB3E}']
    /// <summary>Fläche merken; eine ältere derselben Art in derselben Zeile ersetzt sie.</summary>
    procedure Remember(const AHit: TAtlasInlayPillHit);
    /// <summary>Vergisst alle gemerkten Flächen.</summary>
    procedure Clear;
    /// <summary>Zahl der gemerkten Flächen.</summary>
    function Count: Integer;
    /// <summary>Gemerkte Fläche unter APoint in AFileName bei oberster Zeile ATopRow, die AShown noch gelten lässt.
    /// </summary>
    function Find(const AFileName: string; ATopRow: Integer; const APoint: TPoint;
      const AShown: TAtlasInlayHitShownFunc; out AHit: TAtlasInlayPillHit): Boolean;
  end;

  /// <summary>Speicher der Marken je Datei und Textstand (TAtlasInlayHintStore).</summary>
  IAtlasInlayHintStore = interface
    /// <summary>Vergisst alle Dateien und Marken.</summary>
    ['{91808FF4-06BF-434B-8350-83992940E6C1}']
    procedure Clear;
    /// <summary>Aktueller Text AText der Datei AFileName; ein anderer Text verwirft ihre Marken.</summary>
    procedure SetText(const AFileName, AText: string);
    /// <summary>Fehlen im Bereich AFirst bis ALast Zeilen? Dann der zu holende Bereich AFrom bis ATo.</summary>
    function Missing(const AFileName: string; AFirst, ALast: Integer; out AFrom, ATo: Integer): Boolean;
    /// <summary>Übernimmt die Marken AHints des Servers für die Zeilen AFrom bis ATo zu AText; veraltet
    /// verworfen.</summary>
    procedure Put(const AFileName, AText: string; AFrom, ATo: Integer; const AHints: TArray<TAtlasInlayHint>);
    /// <summary>Steht in Zeile ALine die Marke einer Methode ohne Self? ACharacter: Ende des Methodenkopfs.</summary>
    function MethodOnLine(const AFileName: string; ALine: Integer; out ACharacter: Integer): Boolean;
    /// <summary>Text der Zeile ALine im Speicher in AText; False ohne.</summary>
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    /// <summary>Marken der Zeile ALine, ohne Einstellungen; False, wenn es keine gibt.</summary>
    function StoredLine(const AFileName: string; ALine: Integer; const ATexts: TAtlasInlayTexts;
      out AHints: TAtlasInlayLine): Boolean;
  end;

  /// <summary>Was die Inlay-Hints holen und zeichnen (TAtlasInlayPlan), dazu neuer Speicher und neue Klickflächen.
  /// </summary>
  IAtlasInlayRules = interface
    ['{1169E1BB-0A73-4551-B26E-B332F8FD956D}']
    /// <summary>Pascal-Datei (.pas, .dpr, .dpk, .inc)? Nur dort gibt es Marken.</summary>
    function IsSource(const AFileName: string): Boolean;
    /// <summary>Jetzt holen (Tipp-Pause vorbei, keine Wartezeit, Code zu sehen)?</summary>
    function FetchDue(AHasView, AChanged: Boolean; AQuietMs: UInt64; ARetryReached, ACodeInFront: Boolean): Boolean;
    /// <summary>Sichtbare Zeilen (0-basiert, ALast exklusiv) zur obersten Zeile ATopRow (1-basiert).</summary>
    procedure VisibleLines(ATopRow, ARows: Integer; out AFirst, ALast: Integer);
    /// <summary>Nur eingeschaltete und nicht ausgeblendete Arten; True, wenn etwas bleibt.</summary>
    function KeepShown(var AHints: TAtlasInlayLine; AOn: TAtlasInlayKinds; AEndOn: Boolean;
      const AHidden: TAtlasInlayHiddenFunc): Boolean;
    /// <summary>Entspricht die Zeile im Editor der im Speicher?</summary>
    function SameLine(const AEditorLine, AStored: string; ATabWidth: Integer): Boolean;
    /// <summary>Spalte der ersten Marke hinter dem Zeilenende.</summary>
    function TailColumn(const AStored: string; ATabWidth: Integer): Integer;
    /// <summary>Schrift der Pillen zur Editorschrift.</summary>
    function FontSize(AEditorSize: Integer): Integer;
    /// <summary>Zählt der Mausklick: links ohne Umschalt, Strg und Alt.</summary>
    function CountsAsClick(ALeft: Boolean; AShift: TShiftState): Boolean;
    /// <summary>Gilt die gemerkte Fläche AHit noch?</summary>
    function HitStillShown(const AHit: TAtlasInlayPillHit; AEndOn, AMethodOn, AMethodStored: Boolean;
      AMethodCharacter: Integer): Boolean;
    /// <summary>Neuer, leerer Speicher der Marken.</summary>
    function NewStore: IAtlasInlayHintStore;
    /// <summary>Neue, leere Liste der Klickflächen.</summary>
    function NewHits: IAtlasInlayPillHits;
  end;

implementation

end.
