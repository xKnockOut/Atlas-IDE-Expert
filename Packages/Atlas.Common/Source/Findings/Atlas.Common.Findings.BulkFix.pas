/// <summary>Sammelkorrektur (#1352): wendet die sicheren Korrekturen ausgewählter Regeln auf ganze Dateien
/// an.</summary>
/// <remarks>
/// Sammelkorrektur (#1352): wendet die sicheren Korrekturen ausgewählter Regeln
/// auf ganze Dateien an, für die Kommandozeile (--fix), MCP (fix_findings) und
/// den Befehl „Alle sicheren Treffer korrigieren …“ des Plugins.
///
/// - Ein Treffer zählt nur mit Konfidenz ab MinConfidence (fix.minConfidence,
///   Vorgabe hoch) und nur mit genau einer Korrektur, die Text der geprüften
///   Datei ändert, als sicher markiert ist (TRuleFix.Safe) und zu einer Regel
///   gehört, die der Katalog mit "safeFix" kennzeichnet. Weitere, nicht sichere
///   Korrekturen daneben (begin … end in der ganzen Methode) stören nicht, wie
///   bei source.fixAll. Korrekturen mit Auswahl (mehrere sichere, Alternative)
///   oder in der Formulardatei sind nie sicher.
/// - Ändert eine Korrektur außer der geprüften Datei andere mit (Formular-
///   Kommentar der .dpr gleicht die .dproj an), zählt sie nur, wenn der Aufrufer
///   diese Dateien über ReadOther lesen lässt und sie keine Merge-Konflikte
///   enthalten; sonst bleibt sie unsicher. Die
///   Änderungen dort beziehen sich auf den gelesenen Text (die Regel liest die
///   andere Datei in jedem Durchgang unverändert), eine spätere Korrektur
///   derselben Stelle ersetzt die frühere. Das Ergebnis steht in Others.
/// - Je Durchgang werden die Korrekturen nach Position von hinten nach vorn
///   genommen; überlappt eine eine schon genommene, bleibt sie für den nächsten
///   Durchgang, der den geänderten Text neu prüft. Neue sichere Treffer, die erst durch eine Korrektur entstehen
///   (die Korrektur einer Regel erzeugt einen Treffer einer anderen, #2612), bekommen ebenfalls einen Durchgang.
///   Höchstens cMaxPasses Durchgänge; was danach noch überlappt, zählt als Konflikt.
/// - Kehrt ein Durchgang zu einem früheren Text zurück (zwei Korrekturen heben einander auf), kreisen die Regeln
///   der Durchgänge dazwischen (#2612): Die Datei bleibt unverändert (Cycle nennt die Regeln, "a ↔ b") und die
///   Zusammenfassung führt den Kreis auf, statt nur einen Konflikt zu zählen. Der Vergleich braucht keinen weiteren
///   Prüflauf: Die Texte und die Regeln der Durchgänge stehen schon fest.
/// - Am Ende darf der Text nicht mehr Syntaxfehler haben als vorher, sonst
///   bleibt die Datei unverändert (Rejected).
/// - Die Zeilentabelle (TBulkFixLineMap) führt jede Zeile des geänderten Texts
///   auf ihre Zeile im Ausgangstext zurück; so wirken --changed-lines und
///   Filter nach Zeilen auch im zweiten und dritten Durchgang.
/// - WriteAll schreibt alle Dateien oder keine: Scheitert eine, werden die schon
///   geschriebenen zurückgesetzt (derselbe Weg wie rename_symbol, #61).</remarks>
unit Atlas.Common.Findings.BulkFix;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileBatch,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Warum ein Treffer nicht korrigiert wurde.</summary>
{$SCOPEDENUMS ON}
  TBulkFixSkip = (
    /// <summary>Konfidenz unter fix.minConfidence (bzw. minConfidence des Aufrufs).</summary>
    Confidence,
    /// <summary>Die Regel bietet keine Korrektur an, die Text ändert.</summary>
    NoFix,
    /// <summary>Keine sichere Korrektur: Regel ohne safeFix, Korrektur nicht sicher, mehrere Kandidaten, andere
    /// Dateien.</summary>
    Unsafe,
    /// <summary>Überlappt nach dem letzten Durchgang noch eine andere Korrektur.</summary>
    Conflict);
{$SCOPEDENUMS OFF}

  TBulkFixSkipCounts = array[TBulkFixSkip] of Integer;

  /// <summary>Was korrigiert werden soll.</summary>
  TBulkFixOptions = record
  public const
    /// <summary>Eintrag für alle Regeln in der Liste von --fix bzw. fix_findings.</summary>
    cAll = 'all';
  public
    /// <summary>Kennungen der Regeln (klein); nur mit All = False.</summary>
    Rules: TArray<string>;
    /// <summary>--fix all: alle Regeln.</summary>
    All: Boolean;
    /// <summary>Untergrenze der Konfidenz (fix.minConfidence, Vorgabe High).</summary>
    MinConfidence: TRuleConfidence;
    /// <summary>Regeln mit "safeFix" im Katalog (klein).</summary>
    SafeRules: TArray<string>;
    /// <summary>Liest andere Dateien, die eine Korrektur mit ändert, so wie die Regel sie gelesen hat; nil =
    /// Korrekturen mit anderen Dateien bleiben unsicher.</summary>
    ReadOther: TDocumentReadText;
    /// <summary>Regeln aus der Liste von --fix bzw. fix_findings ("all" = alle), Untergrenze und die Regeln mit
    /// sicherer Korrektur (ASafeRules, klein; TRuleBulkFix.SafeRulesOf aus dem Katalog).</summary>
    class function Create(const ARules: TArray<string>; AMinConfidence: TRuleConfidence;
      const ASafeRules: TArray<string>): TBulkFixOptions; static;
    /// <summary>True, wenn alle Regeln gewählt sind oder ARuleId in Rules steht (ohne Groß-/Kleinschreibung).</summary>
    function Wants(const ARuleId: string): Boolean;
  end;

  /// <summary>Zeile im Ausgangstext zu jeder Zeile des geänderten Texts.</summary>
  TBulkFixLineMap = record
  private
    /// <summary>nil = unverändert (Zeile n ist Zeile n).</summary>
    FLines: TArray<Integer>;
  public
    /// <summary>Zuordnung ohne Verschiebung: jede Zeile bleibt, wo sie ist.</summary>
    class function Identity: TBulkFixLineMap; static;
    /// <summary>Zeile im Ausgangstext; außerhalb der Tabelle die Zeile selbst.</summary>
    function Original(ALine: Integer): Integer;
    /// <summary>Tabelle für den Text nach AEdits (ohne Überlappung) auf einem Text mit ALineCount Zeilen. Neue Zeilen
    /// einer Korrektur gehören zu deren erster Zeile, die Zeile mit ihrem Ende zu deren letzter.</summary>
    function After(ALineCount: Integer; const AEdits: TArray<TTextEdit>): TBulkFixLineMap;
  end;

  /// <summary>Treffer für AText; ALines führt dessen Zeilen auf den Ausgangstext zurück, etwa für --changed-lines.
  /// Gibt schon gefilterte Treffer zurück (Baseline, Bereich, Regeln).</summary>
  TBulkFixCheck = reference to function(const AText: string; const ALines: TBulkFixLineMap): TArray<TRuleFinding>;
  /// <summary>Anzahl der Syntaxfehler in AText mit den Symbolen der Datei.</summary>
  TBulkFixSyntaxErrors = reference to function(const AText: string): Integer;
  TBulkFixWrite = Atlas.Common.Documents.FileBatch.TFileBatchWrite;

  TBulkFixRuleCount = record
    RuleId: string;
    Count: Integer;
  end;

  /// <summary>Andere Datei, die die Korrekturen einer Datei mit ändern (.dproj zur .dpr).</summary>
  TBulkFixOtherFile = record
    FileName: string;
    OldText: string;
    NewText: string;
  end;

  /// <summary>Ergebnis einer Datei.</summary>
  TBulkFixFile = record
    FileName: string;
    OldText: string;
    /// <summary>Text nach den Korrekturen; gleich OldText, wenn nichts geändert oder verworfen wurde.</summary>
    NewText: string;
    /// <summary>Korrekturen je Regel, in der Reihenfolge des ersten Auftretens.</summary>
    Applied: TArray<TBulkFixRuleCount>;
    Skipped: TBulkFixSkipCounts;
    /// <summary>Meldungen der Treffer ohne Korrektur ("regel: Meldung"); sie sagen oft, was stattdessen
    /// hilft.</summary>
    NoFixMessages: TArray<string>;
    Passes: Integer;
    /// <summary>Verworfen, weil neue Syntaxfehler entstanden wären; NewText = OldText.</summary>
    Rejected: Boolean;
    /// <summary>Regeln, deren Korrekturen einander aufheben ("a ↔ b"; eine einzelne Regel allein); '' ohne Kreis.
    /// Mit Kreis bleibt die Datei unverändert (NewText = OldText) und ohne angewendete Korrekturen.</summary>
    Cycle: string;
    /// <summary>Zeilen von NewText im Ausgangstext, etwa um danach verbliebene Treffer zu filtern.</summary>
    Lines: TBulkFixLineMap;
    /// <summary>Geänderte andere Dateien (nur mit TBulkFixOptions.ReadOther); nil, wenn verworfen.</summary>
    Others: TArray<TBulkFixOtherFile>;
    /// <summary>Text geändert und nicht verworfen.</summary>
    function Changed: Boolean;
    /// <summary>Anzahl der angewendeten Korrekturen.</summary>
    function FixCount: Integer;
  end;

  EBulkFixWrite = Atlas.Common.Documents.FileBatch.EFileBatchWrite;

  /// <summary>Liest andere Dateien für TBulkFixOptions.ReadOther von der Platte, wie die Regeln sie lesen (Bytes,
  /// TFileEncoding.Decode), und merkt sich ihr Format zum Zurückschreiben. Nie eine gesperrte Datei: die
  /// korrigierten selbst und andere Dateien, die schon zu einer früheren gehören (Lock); sonst änderten zwei
  /// Ergebnisse dieselbe Datei, jedes vom selben Ausgangstext aus.</summary>
  TBulkFixOtherReader = class
  private
    FLocked: TArray<string>;
    FFormats: TDictionary<string, TFileFormat>;
  public
    /// <summary>AFiles: die Dateien, die korrigiert werden.</summary>
    constructor Create(const AFiles: TArray<string>);
    destructor Destroy; override;
    /// <summary>Liest eine weitere Datei, die eine Korrektur mitändert, und merkt sich ihr Format für das
    /// Zurückschreiben. False, wenn sie gesperrt (wird selbst korrigiert oder ist schon vergeben), nicht vorhanden
    /// oder nicht lesbar ist; dann AText = ''.</summary>
    function Read(const AFileName: string; out AText: string): Boolean;
    /// <summary>Für TBulkFixOptions.ReadOther; gilt, solange das Objekt lebt.</summary>
    function Reader: TDocumentReadText;
    /// <summary>Sperrt die anderen Dateien von AFile für die folgenden.</summary>
    procedure Lock(const AFile: TBulkFixFile);
    /// <summary>Format, mit dem Read AFileName gelesen hat.</summary>
    function TryGetFormat(const AFileName: string; out AFormat: TFileFormat): Boolean;
  end;

  TBulkFix = class
  public const
    cMaxPasses = 3;
    /// <summary>Kontextzeilen im vereinigten Diff.</summary>
    cDiffContext = 3;
  public
    /// <summary>Die eine sichere Korrektur von AFinding; sonst False und der Grund in ASkip.</summary>
    class function SafeFixOf(const AFinding: TRuleFinding; const AOptions: TBulkFixOptions; out AFix: TRuleFix;
      out ASkip: TBulkFixSkip): Boolean; static;
    /// <summary>Korrigiert AText von AFileName (siehe Unit-Kopf). ACheck prüft je Durchgang, ASyntaxErrors zählt die
    /// Syntaxfehler vorher und nachher.</summary>
    class function Run(const AFileName, AText: string; const AOptions: TBulkFixOptions; const ACheck: TBulkFixCheck;
      const ASyntaxErrors: TBulkFixSyntaxErrors): TBulkFixFile; static;
    /// <summary>Haben sich A und B überlappt? Bereiche, die sich nur berühren, nicht; zwei Einfügungen an derselben
    /// Stelle schon (ihre Reihenfolge wäre offen).</summary>
    class function Overlaps(const A, B: TTextRange): Boolean; static;
    /// <summary>Vereinigter Diff (TTextDiff.Unified) einer Datei mit ihrem Namen ADisplayName (z. B. relativ, mit /),
    /// danach die anderen Dateien im Ordner von ADisplayName. Leer ohne Änderung.</summary>
    class function Diff(const ADisplayName: string; const AFile: TBulkFixFile): string; static;
    /// <summary>Zusammenfassung für stderr bzw. den Bericht: Dateien, Korrekturen je Regel, übersprungene Treffer
    /// je Grund und verworfene Dateien; Zeilen mit ALineBreak.</summary>
    class function Summary(const AFiles: TArray<TBulkFixFile>; ADryRun: Boolean; const ALineBreak: string): string;
      static;
    /// <summary>Alle geänderten Dateien aus AFiles samt ihren Others schreiben oder keine (TFileBatch.WriteAll):
    /// Scheitert eine, werden die schon geschriebenen auf OldText zurückgesetzt und EBulkFixWrite ausgelöst. Liefert
    /// die Anzahl der Dateien.</summary>
    class function WriteAll(const AFiles: TArray<TBulkFixFile>; const AWrite: TBulkFixWrite): Integer; static;
    /// <summary>Untergrenze eines Aufrufs (fix_findings, Befehl des Plugins): ARequested ("medium", "high"; ''
    /// = Einstellung) darf ASetting (fix.minConfidence) nur anheben. False mit Grund in AError.</summary>
    class function MinConfidenceOf(ASetting: TRuleConfidence; const ARequested: string;
      out AConfidence: TRuleConfidence; out AError: string): Boolean; static;
    /// <summary>Syntaxfehler eines Texts mit den Symbolen und Include-Dateien aus ASource.</summary>
    class function SyntaxErrorsWith(const ASource: TPascalSource): TBulkFixSyntaxErrors; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Classes,
  System.Generics.Defaults,
  Atlas.Text.Lines,
  Atlas.Text.Diff,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Documents.TextChanges,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.PathKeys,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TBulkFixText = (MinConfidenceValues, MinConfidenceBelow, Skipped, Preview, Written, Discarded, NoFixMessage,
    MoreNoFix, CycleOne, CycleMany);

const
  /// <summary>Höchstens so viele Treffer ohne Korrektur in der Zusammenfassung.</summary>
  cMaxNoFixMessages = 5;
  cTexts: array[TBulkFixText] of TAtlasText = (
    (De: 'minConfidence ist "medium" oder "high"'; En: 'minConfidence is "medium" or "high"'),
    (De: 'minConfidence "%s" liegt unter fix.minConfidence (%s)';
     En: 'minConfidence "%s" is below fix.minConfidence (%s)'),
    (De: 'Übersprungen: %d mit zu niedriger Konfidenz, %d unsicher, %d Konflikt, %d ohne Korrektur';
     En: 'Skipped: %d with too low confidence, %d unsafe, %d conflict, %d without fix'),
    (De: 'Vorschau: %d Korrekturen in %d Dateien, nichts geschrieben';
     En: 'Preview: %d fixes in %d files, nothing written'),
    (De: '%d Korrekturen in %d Dateien geschrieben'; En: '%d fixes written in %d files'),
    (De: 'Verworfen (die Korrekturen hätten Syntaxfehler erzeugt): %s';
     En: 'Discarded (the fixes would have caused syntax errors): %s'),
    (De: '  Ohne Korrektur in %s: %s'; En: '  Without fix in %s: %s'),
    (De: '  … und %d weitere ohne Korrektur'; En: '  … and %d more without fix'),
    (De: 'Kreis in 1 Datei: %s, nicht korrigiert'; En: 'Cycle in 1 file: %s, not fixed'),
    (De: 'Kreis in %d Dateien: %s, nicht korrigiert'; En: 'Cycle in %d files: %s, not fixed'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Korrektur eines Treffers für einen Durchgang.</summary>
  TCandidate = record
    RuleId: string;
    Fix: TRuleFix;
    /// <summary>Früheste Stelle der Edits.</summary>
    Start: TTextPosition;
  end;

  /// <summary>Texte nach jedem Durchgang und die Regeln, die ihn erzeugt haben (#2612): Kehrt ein Durchgang zu einem
  /// früheren Text zurück, kreisen die Korrekturen der Durchgänge dazwischen.</summary>
  TPassHistory = record
  private
    /// <summary>Text vor dem ersten und nach jedem Durchgang.</summary>
    FTexts: TArray<string>;
    /// <summary>Regeln der Durchgänge; Eintrag n gehört zu Durchgang n + 1.</summary>
    FRules: TArray<TArray<string>>;
  public
    /// <summary>Verlauf, der mit dem Text AText beginnt.</summary>
    class function Start(const AText: string): TPassHistory; static;
    /// <summary>Text nach einem Durchgang, der die Regeln ARules angewendet hat.</summary>
    procedure Add(const AText: string; const ARules: TArray<string>);
    /// <summary>Regeln des Kreises (" ↔ " getrennt), wenn der letzte Text schon einmal da war; sonst ''.</summary>
    function Cycle: string;
  end;

  /// <summary>Änderung in einer anderen Datei und der Durchgang, der sie genommen hat.</summary>
  TOtherEdit = record
    Edit: TTextEdit;
    Pass: Integer;
  end;

  /// <summary>Eine andere Datei: Text, wie ReadOther ihn liefert, und die genommenen Änderungen.</summary>
  TOtherText = class
  private
    FFileName: string;
    FText: string;
    FReadable: Boolean;
    FEdits: TList<TOtherEdit>;
  public
    constructor Create(const AFileName: string; const ARead: TDocumentReadText);
    destructor Destroy; override;
    property FileName: string read FFileName;
    property Text: string read FText;
    property Readable: Boolean read FReadable;
    property Edits: TList<TOtherEdit> read FEdits;
  end;

  /// <summary>Andere Dateien der Korrekturen einer Datei über alle Durchgänge. Ihre Bereiche beziehen sich auf den
  /// gelesenen Text: Die Regel liest die andere Datei in jedem Durchgang gleich, nur die geprüfte ändert sich.
  /// </summary>
  TOtherTexts = class
  private
    FMainFile: string;
    FRead: TDocumentReadText;
    FTexts: TObjectList<TOtherText>;
    function TextOf(const AFileName: string): TOtherText;
  public
    constructor Create(const AMainFile: string; const ARead: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Lassen sich alle anderen Dateien von AFix lesen (und ist keine die geprüfte, keine mit
    /// Merge-Konflikt)?</summary>
    function Readable(const AFix: TRuleFix): Boolean;
    /// <summary>Passen die Änderungen von AFix in anderen Dateien zu den genommenen? Dieselbe Stelle aus einem
    /// früheren Durchgang ersetzt AFix (die Regel sah dort schon den korrigierten Text), jede andere Überlappung
    /// nicht.</summary>
    function Fits(const AFix: TRuleFix; APass: Integer): Boolean;
    procedure Take(const AFix: TRuleFix; APass: Integer);
    /// <summary>Geänderte Dateien, in der Reihenfolge des ersten Auftretens.</summary>
    function Results: TArray<TBulkFixOtherFile>;
  end;

function ComparePosition(const A, B: TTextPosition): Integer;
begin
  if A.Line <> B.Line then
  begin
    Result := CompareValue(A.Line, B.Line);
  end
  else
  begin
    Result := CompareValue(A.Character, B.Character);
  end;
end;

function SameRange(const A, B: TTextRange): Boolean;
begin
  Result := (ComparePosition(A.StartPos, B.StartPos) = 0) and (ComparePosition(A.EndPos, B.EndPos) = 0);
end;

{ TPassHistory }

class function TPassHistory.Start(const AText: string): TPassHistory;
begin
  Result.FTexts := TArray<string>.Create(AText);
  Result.FRules := nil;
end;

procedure TPassHistory.Add(const AText: string; const ARules: TArray<string>);
begin
  FTexts := FTexts + [AText];
  FRules := FRules + [ARules];
end;

function TPassHistory.Cycle: string;
var
  mLast, mFrom, mPass: Integer;
  mRule: string;
  mNames: TArray<string>;
begin
  Result := '';
  mLast := High(FTexts);
  // Ein Kreis ändert den Text und führt zu ihm zurück: Folgt dem früheren Text derselbe Text (ein Durchgang ohne
  // Wirkung), ist es keiner.
  for mFrom := 0 to mLast - 2 do
  begin
    if (FTexts[mFrom] = FTexts[mLast]) and (FTexts[mFrom + 1] <> FTexts[mFrom]) then
    begin
      // Die Durchgänge mFrom + 1 bis mLast haben den Kreis gelaufen: ihre Regeln, jede einmal.
      mNames := nil;
      for mPass := mFrom to mLast - 1 do
      begin
        for mRule in FRules[mPass] do
        begin
          if not MatchStr(mRule, mNames) then
          begin
            mNames := mNames + [mRule];
          end;
        end;
      end;
      Exit(string.Join(' ↔ ', mNames));
    end;
  end;
end;

{ TOtherText }

constructor TOtherText.Create(const AFileName: string; const ARead: TDocumentReadText);
begin
  inherited Create;
  FFileName := AFileName;
  FEdits := TList<TOtherEdit>.Create;
  // Konfliktmarken in der anderen Datei (.dproj): Die Regel las sie als Text, ihre Bereiche taugen dort nicht.
  FReadable := Assigned(ARead) and ARead(AFileName, FText) and not TConflictMarkers.HasMarkers(FText);
end;

destructor TOtherText.Destroy;
begin
  FEdits.Free;
  inherited Destroy;
end;

{ TOtherTexts }

constructor TOtherTexts.Create(const AMainFile: string; const ARead: TDocumentReadText);
begin
  inherited Create;
  FMainFile := AMainFile;
  FRead := ARead;
  FTexts := TObjectList<TOtherText>.Create;
end;

destructor TOtherTexts.Destroy;
begin
  FTexts.Free;
  inherited Destroy;
end;

function TOtherTexts.TextOf(const AFileName: string): TOtherText;
var
  mText: TOtherText;
begin
  for mText in FTexts do
  begin
    if TPathKeys.Same(mText.FileName, AFileName) then
    begin
      Exit(mText);
    end;
  end;
  Result := TOtherText.Create(AFileName, FRead);
  FTexts.Add(Result);
end;

function TOtherTexts.Readable(const AFix: TRuleFix): Boolean;
var
  mFile: TRuleFileEdits;
begin
  for mFile in AFix.OtherFiles do
  begin
    if TPathKeys.Same(mFile.FileName, FMainFile) or not TextOf(mFile.FileName).Readable then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TOtherTexts.Fits(const AFix: TRuleFix; APass: Integer): Boolean;
var
  mFile: TRuleFileEdits;
  mEdit: TTextEdit;
  mTaken: TOtherEdit;
begin
  for mFile in AFix.OtherFiles do
  begin
    for mEdit in mFile.Edits do
    begin
      for mTaken in TextOf(mFile.FileName).Edits do
      begin
        if TBulkFix.Overlaps(mEdit.Range, mTaken.Edit.Range) and
          not ((mTaken.Pass < APass) and SameRange(mEdit.Range, mTaken.Edit.Range)) then
        begin
          Exit(False);
        end;
      end;
    end;
  end;
  Result := True;
end;

procedure TOtherTexts.Take(const AFix: TRuleFix; APass: Integer);
var
  mFile: TRuleFileEdits;
  mEdit: TTextEdit;
  mText: TOtherText;
  mIndex: Integer;
  mTaken: TOtherEdit;
begin
  for mFile in AFix.OtherFiles do
  begin
    mText := TextOf(mFile.FileName);
    for mEdit in mFile.Edits do
    begin
      for mIndex := mText.Edits.Count - 1 downto 0 do
      begin
        if SameRange(mText.Edits[mIndex].Edit.Range, mEdit.Range) then
        begin
          mText.Edits.Delete(mIndex);
        end;
      end;
      mTaken.Edit := mEdit;
      mTaken.Pass := APass;
      mText.Edits.Add(mTaken);
    end;
  end;
end;

function TOtherTexts.Results: TArray<TBulkFixOtherFile>;
var
  mText: TOtherText;
  mEdits: TArray<TTextEdit>;
  mTaken: TOtherEdit;
  mOther: TBulkFixOtherFile;
begin
  Result := nil;
  for mText in FTexts do
  begin
    mEdits := nil;
    for mTaken in mText.Edits do
    begin
      mEdits := mEdits + [mTaken.Edit];
    end;
    mOther.FileName := mText.FileName;
    mOther.OldText := mText.Text;
    mOther.NewText := TTextChanges.Apply(mText.Text, mEdits);
    if mOther.NewText <> mOther.OldText then
    begin
      Result := Result + [mOther];
    end;
  end;
end;

function LineBreaksIn(const AText: string): Integer;
begin
  Result := Length(TTextLines.SplitLines(AText)) - 1;
end;

{ TBulkFixOptions }

class function TBulkFixOptions.Create(const ARules: TArray<string>; AMinConfidence: TRuleConfidence;
  const ASafeRules: TArray<string>): TBulkFixOptions;
var
  mRule: string;
begin
  Result := Default(TBulkFixOptions);
  Result.MinConfidence := AMinConfidence;
  Result.SafeRules := ASafeRules;
  for mRule in ARules do
  begin
    if SameText(Trim(mRule), cAll) then
    begin
      Result.All := True;
    end
    else if Trim(mRule) <> '' then
    begin
      Result.Rules := Result.Rules + [LowerCase(Trim(mRule))];
    end;
  end;
end;

function TBulkFixOptions.Wants(const ARuleId: string): Boolean;
begin
  Result := All or (IndexText(ARuleId, Rules) >= 0);
end;

{ TBulkFixLineMap }

class function TBulkFixLineMap.Identity: TBulkFixLineMap;
begin
  Result.FLines := nil;
end;

function TBulkFixLineMap.Original(ALine: Integer): Integer;
begin
  if (FLines = nil) or (ALine < 0) or (ALine > High(FLines)) then
  begin
    Result := ALine;
  end
  else
  begin
    Result := FLines[ALine];
  end;
end;

/// <summary>AEdits nach Anfang, bei gleichem Anfang nach Ende.</summary>
function SortedEdits(const AEdits: TArray<TTextEdit>): TArray<TTextEdit>;
begin
  Result := Copy(AEdits);
  TArray.Sort<TTextEdit>(Result, TComparer<TTextEdit>.Construct(
    function(const A, B: TTextEdit): Integer
    begin
      Result := ComparePosition(A.Range.StartPos, B.Range.StartPos);
      if Result = 0 then
      begin
        Result := ComparePosition(A.Range.EndPos, B.Range.EndPos);
      end;
    end));
end;

/// <summary>Zeilen bis einschließlich der Korrektur AEdit in AList; ACursor ist die erste noch nicht
/// eingetragene Zeile des Ausgangstexts.</summary>
procedure AddEditLines(const AMap: TBulkFixLineMap; AList: TList<Integer>; const AEdit: TTextEdit;
  var ACursor: Integer);
var
  mLine, mBreaks, mBreak, mStart, mEnd: Integer;
begin
  mStart := AEdit.Range.StartPos.Line;
  mEnd := Max(mStart, AEdit.Range.EndPos.Line);
  mBreaks := LineBreaksIn(AEdit.NewText);
  // Liegt der Anfang in der Zeile, in der die vorige Korrektur endet, steht diese Zeile schon in der Tabelle.
  if mStart >= ACursor then
  begin
    for mLine := ACursor to mStart - 1 do
    begin
      AList.Add(AMap.Original(mLine));
    end;
    // Ganze Zeilen gelöscht: Die Zeile beginnt mit dem Rest der letzten Zeile der Korrektur.
    if (mBreaks = 0) and (AEdit.Range.StartPos.Character = 0) and (AEdit.NewText = '') then
    begin
      AList.Add(AMap.Original(mEnd));
    end
    else
    begin
      AList.Add(AMap.Original(mStart));
    end;
  end;
  for mBreak := 1 to mBreaks - 1 do
  begin
    AList.Add(AMap.Original(mStart));
  end;
  if mBreaks > 0 then
  begin
    AList.Add(AMap.Original(mEnd));
  end;
  ACursor := Max(ACursor, mEnd + 1);
end;

function TBulkFixLineMap.After(ALineCount: Integer; const AEdits: TArray<TTextEdit>): TBulkFixLineMap;
var
  mEdit: TTextEdit;
  mList: TList<Integer>;
  mCursor, mLine: Integer;
begin
  mList := TList<Integer>.Create;
  try
    mCursor := 0;
    for mEdit in SortedEdits(AEdits) do
    begin
      AddEditLines(Self, mList, mEdit, mCursor);
    end;
    for mLine := mCursor to ALineCount - 1 do
    begin
      mList.Add(Original(mLine));
    end;
    Result.FLines := mList.ToArray;
  finally
    mList.Free;
  end;
end;

{ TBulkFixFile }

function TBulkFixFile.Changed: Boolean;
begin
  Result := not Rejected and (NewText <> OldText);
end;

function TBulkFixFile.FixCount: Integer;
var
  mCount: TBulkFixRuleCount;
begin
  Result := 0;
  for mCount in Applied do
  begin
    Inc(Result, mCount.Count);
  end;
end;

{ TBulkFix }

class function TBulkFix.SafeFixOf(const AFinding: TRuleFinding; const AOptions: TBulkFixOptions; out AFix: TRuleFix;
  out ASkip: TBulkFixSkip): Boolean;
var
  mFix: TRuleFix;
  mCount, mTextFixes: Integer;
begin
  Result := False;
  AFix := Default(TRuleFix);
  if Ord(AFinding.Confidence) < Ord(AOptions.MinConfidence) then
  begin
    ASkip := TBulkFixSkip.Confidence;
    Exit;
  end;
  // Nur Korrekturen, die Text ändern: Sprünge und „Graph zeigen“ zählen nicht. Genommen wird die eine sichere
  // Korrektur wie bei source.fixAll; weitere, nicht sichere (begin … end in der ganzen Methode) bleiben eine
  // Auswahl für den Benutzer. Zwei sichere sind selbst eine Auswahl.
  mTextFixes := 0;
  mCount := 0;
  for mFix in AFinding.Fixes do
  begin
    if (mFix.Edits <> nil) or (mFix.OtherFiles <> nil) then
    begin
      Inc(mTextFixes);
      if mFix.Safe and not mFix.Alternative then
      begin
        Inc(mCount);
        AFix := mFix;
      end;
    end;
  end;
  if mTextFixes = 0 then
  begin
    ASkip := TBulkFixSkip.NoFix;
    Exit;
  end;
  ASkip := TBulkFixSkip.Unsafe;
  if (mCount <> 1) or (IndexText(AFinding.RuleId, AOptions.SafeRules) < 0) or
    ((AFix.OtherFiles <> nil) and not Assigned(AOptions.ReadOther)) or (AFix.FileName <> '') or (AFix.Edits = nil) then
  begin
    AFix := Default(TRuleFix);
    Exit;
  end;
  Result := True;
end;

class function TBulkFix.Overlaps(const A, B: TTextRange): Boolean;
begin
  if A.StartPos = B.StartPos then
  begin
    Exit(True);
  end;
  Result := (ComparePosition(A.StartPos, B.EndPos) < 0) and (ComparePosition(B.StartPos, A.EndPos) < 0);
end;

/// <summary>Vereinigter Diff von AOld nach ANew unter ADisplayName.</summary>
function UnifiedDiff(const ADisplayName, AOld, ANew: string): string;
begin
  Result := string.Join(sLineBreak, TTextDiff.Unified('a/' + ADisplayName, 'b/' + ADisplayName,
    TTextLines.SplitLines(AOld), TTextLines.SplitLines(ANew), TBulkFix.cDiffContext)) + sLineBreak;
end;

class function TBulkFix.Diff(const ADisplayName: string; const AFile: TBulkFixFile): string;
var
  mOther: TBulkFixOtherFile;
  mFolder: string;
begin
  if not AFile.Changed then
  begin
    Exit('');
  end;
  Result := UnifiedDiff(ADisplayName, AFile.OldText, AFile.NewText);
  // Andere Dateien liegen neben der geprüften (.dproj neben .dpr): Ordner des Anzeigenamens, Name der Datei.
  mFolder := Copy(ADisplayName, 1, LastDelimiter('/\', ADisplayName));
  for mOther in AFile.Others do
  begin
    Result := Result + UnifiedDiff(mFolder + Copy(mOther.FileName, LastDelimiter('/\', mOther.FileName) + 1,
      MaxInt), mOther.OldText, mOther.NewText);
  end;
end;

class function TBulkFix.WriteAll(const AFiles: TArray<TBulkFixFile>; const AWrite: TBulkFixWrite): Integer;
var
  mFile: TBulkFixFile;
  mOther: TBulkFixOtherFile;
  mNames, mOld, mNew: TArray<string>;
begin
  mNames := nil;
  mOld := nil;
  mNew := nil;
  for mFile in AFiles do
  begin
    if mFile.Changed then
    begin
      mNames := mNames + [mFile.FileName];
      mOld := mOld + [mFile.OldText];
      mNew := mNew + [mFile.NewText];
      for mOther in mFile.Others do
      begin
        mNames := mNames + [mOther.FileName];
        mOld := mOld + [mOther.OldText];
        mNew := mNew + [mOther.NewText];
      end;
    end;
  end;
  Result := TFileBatch.WriteAll(mNames, mOld, mNew, AWrite);
end;

class function TBulkFix.MinConfidenceOf(ASetting: TRuleConfidence; const ARequested: string;
  out AConfidence: TRuleConfidence; out AError: string): Boolean;
begin
  AError := '';
  AConfidence := ASetting;
  if Trim(ARequested) = '' then
  begin
    Exit(True);
  end;
  Result := TConfigurationParser.TryParseConfidence(Trim(ARequested), AConfidence) and
    (AConfidence <> TRuleConfidence.Low);
  if not Result then
  begin
    AError := cTexts[TBulkFixText.MinConfidenceValues].Text;
    Exit;
  end;
  if Ord(AConfidence) < Ord(ASetting) then
  begin
    AError := cTexts[TBulkFixText.MinConfidenceBelow].Fmt([Trim(ARequested),
      TFindingsOutput.ConfidenceText(ASetting)]);
    Result := False;
  end;
end;

/// <summary>Zählt eine angewendete Korrektur der Regel ARuleId.</summary>
procedure CountRule(var AApplied: TArray<TBulkFixRuleCount>; const ARuleId: string; ACount: Integer);
var
  mPosition: Integer;
begin
  for mPosition := 0 to High(AApplied) do
  begin
    if SameText(AApplied[mPosition].RuleId, ARuleId) then
    begin
      Inc(AApplied[mPosition].Count, ACount);
      Exit;
    end;
  end;
  SetLength(AApplied, Length(AApplied) + 1);
  AApplied[High(AApplied)].RuleId := ARuleId;
  AApplied[High(AApplied)].Count := ACount;
end;

/// <summary>Regeln, deren Zahl in AAfter über der in ABefore liegt: die eines Durchgangs.</summary>
function RulesSince(const ABefore, AAfter: TArray<TBulkFixRuleCount>): TArray<string>;
var
  mCount, mOld: TBulkFixRuleCount;
  mWas: Integer;
begin
  Result := nil;
  for mCount in AAfter do
  begin
    mWas := 0;
    for mOld in ABefore do
    begin
      if SameText(mOld.RuleId, mCount.RuleId) then
      begin
        mWas := mOld.Count;
      end;
    end;
    if mCount.Count > mWas then
    begin
      Result := Result + [mCount.RuleId];
    end;
  end;
end;

/// <summary>Kandidat zu AFix mit der frühesten Stelle seiner Edits.</summary>
function CandidateOf(const ARuleId: string; const AFix: TRuleFix): TCandidate;
var
  mEdit: TTextEdit;
begin
  Result.RuleId := ARuleId;
  Result.Fix := AFix;
  Result.Start := AFix.Edits[0].Range.StartPos;
  for mEdit in AFix.Edits do
  begin
    if ComparePosition(mEdit.Range.StartPos, Result.Start) < 0 then
    begin
      Result.Start := mEdit.Range.StartPos;
    end;
  end;
end;

/// <summary>Sichere Korrekturen aus AFindings von hinten nach vorn; bei gleicher Stelle nach Regel und Titel,
/// damit die Reihenfolge feststeht (Sort ist nicht stabil). Übersprungene zählen nur mit ACountSkipped, also nach
/// dem Ausgangstext; spätere Durchgänge sehen dieselben Treffer noch einmal.</summary>
function CandidatesOf(const AFindings: TArray<TRuleFinding>; const AOptions: TBulkFixOptions;
  AOthers: TOtherTexts; ACountSkipped: Boolean; var ASkipped: TBulkFixSkipCounts;
  var ANoFixMessages: TArray<string>): TArray<TCandidate>;
var
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mSkip: TBulkFixSkip;
  mMessages: TList<string>;
begin
  Result := nil;
  mMessages := TList<string>.Create;
  try
    mMessages.AddRange(ANoFixMessages);
    for mFinding in AFindings do
    begin
      if not AOptions.Wants(mFinding.RuleId) then
      begin
        Continue;
      end;
      // Lässt sich eine andere Datei der Korrektur nicht lesen, wäre sie nur halb: unsicher.
      if TBulkFix.SafeFixOf(mFinding, AOptions, mFix, mSkip) and AOthers.Readable(mFix) then
      begin
        Result := Result + [CandidateOf(mFinding.RuleId, mFix)];
      end
      else if ACountSkipped then
      begin
        Inc(ASkipped[mSkip]);
        if mSkip = TBulkFixSkip.NoFix then
        begin
          mMessages.Add(mFinding.RuleId + ': ' + mFinding.Message);
        end;
      end;
    end;
    TArray.Sort<TCandidate>(Result, TComparer<TCandidate>.Construct(
      function(const A, B: TCandidate): Integer
      begin
        Result := ComparePosition(B.Start, A.Start);
        if Result = 0 then
        begin
          Result := CompareText(A.RuleId, B.RuleId);
        end;
        if Result = 0 then
        begin
          Result := CompareText(A.Fix.Title, B.Fix.Title);
        end;
      end));
    ANoFixMessages := mMessages.ToArray;
  finally
    mMessages.Free;
  end;
end;

/// <summary>Überlappt keine Änderung aus AEdits eine aus ATaken?</summary>
function FitsBeside(const AEdits: TArray<TTextEdit>; ATaken: TList<TTextEdit>): Boolean;
var
  mEdit, mOther: TTextEdit;
begin
  for mEdit in AEdits do
  begin
    for mOther in ATaken do
    begin
      if TBulkFix.Overlaps(mEdit.Range, mOther.Range) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := True;
end;

/// <summary>Die Edits der Kandidaten, die sich nicht überlappen (auch in anderen Dateien, AOthers): eine Korrektur
/// ganz oder gar nicht, die überlappende kommt im nächsten Durchgang dran (ADeferred).</summary>
function TakeFitting(const ACandidates: TArray<TCandidate>; AOthers: TOtherTexts; APass: Integer;
  var AApplied: TArray<TBulkFixRuleCount>; out ADeferred: Integer): TArray<TTextEdit>;
var
  mCandidate: TCandidate;
  mTaken: TList<TTextEdit>;
begin
  ADeferred := 0;
  mTaken := TList<TTextEdit>.Create;
  try
    for mCandidate in ACandidates do
    begin
      if FitsBeside(mCandidate.Fix.Edits, mTaken) and AOthers.Fits(mCandidate.Fix, APass) then
      begin
        mTaken.AddRange(mCandidate.Fix.Edits);
        AOthers.Take(mCandidate.Fix, APass);
        CountRule(AApplied, mCandidate.RuleId, 1);
      end
      else
      begin
        Inc(ADeferred);
      end;
    end;
    Result := mTaken.ToArray;
  finally
    mTaken.Free;
  end;
end;

/// <summary>Ergebnis einer Datei ohne Änderung: Text und Zeilen bleiben, wie sie sind.</summary>
function UnchangedFile(const AFileName, AText: string): TBulkFixFile;
begin
  Result := Default(TBulkFixFile);
  Result.FileName := AFileName;
  Result.OldText := AText;
  Result.NewText := AText;
  Result.Lines := TBulkFixLineMap.Identity;
end;

class function TBulkFix.Run(const AFileName, AText: string; const AOptions: TBulkFixOptions;
  const ACheck: TBulkFixCheck; const ASyntaxErrors: TBulkFixSyntaxErrors): TBulkFixFile;
var
  mText: string;
  mLines: TBulkFixLineMap;
  mPass, mDeferred: Integer;
  mCandidates: TArray<TCandidate>;
  mTaken: TArray<TTextEdit>;
  mBefore: TArray<TBulkFixRuleCount>;
  mOthers: TOtherTexts;
  mHistory: TPassHistory;
begin
  Result := UnchangedFile(AFileName, AText);
  mText := AText;
  mLines := Result.Lines;
  mOthers := TOtherTexts.Create(AFileName, AOptions.ReadOther);
  mHistory := TPassHistory.Start(AText);
  try
    for mPass := 1 to cMaxPasses do
    begin
      mCandidates := CandidatesOf(ACheck(mText, mLines), AOptions, mOthers, mPass = 1, Result.Skipped,
        Result.NoFixMessages);
      if mCandidates = nil then
      begin
        Break;
      end;
      mBefore := Copy(Result.Applied);
      mTaken := TakeFitting(mCandidates, mOthers, mPass, Result.Applied, mDeferred);
      mLines := mLines.After(TLineTable.Build(mText).LineCount, mTaken);
      mText := TTextChanges.Apply(mText, mTaken);
      Result.Passes := mPass;
      mHistory.Add(mText, RulesSince(mBefore, Result.Applied));
      Result.Cycle := mHistory.Cycle;
      if Result.Cycle <> '' then
      begin
        Break;
      end;
      if (mDeferred > 0) and (mPass = cMaxPasses) then
      begin
        Inc(Result.Skipped[TBulkFixSkip.Conflict], mDeferred);
      end;
    end;
    // Ein Kreis: Die Datei bleibt, wie sie ist, ohne angewendete Korrekturen.
    if Result.Cycle <> '' then
    begin
      Result.Applied := nil;
    end
    // Keine neuen Syntaxfehler: sonst bleibt die Datei, wie sie ist, und die anderen auch.
    else if (mText <> AText) and (ASyntaxErrors(mText) > ASyntaxErrors(AText)) then
    begin
      Result.Rejected := True;
    end
    else if mText <> AText then
    begin
      Result.NewText := mText;
      Result.Lines := mLines;
      Result.Others := mOthers.Results;
    end;
  finally
    mOthers.Free;
  end;
end;

{ TBulkFixOtherReader }

constructor TBulkFixOtherReader.Create(const AFiles: TArray<string>);
begin
  inherited Create;
  FLocked := Copy(AFiles);
  FFormats := TDictionary<string, TFileFormat>.Create;
end;

destructor TBulkFixOtherReader.Destroy;
begin
  FFormats.Free;
  inherited Destroy;
end;

function TBulkFixOtherReader.Read(const AFileName: string; out AText: string): Boolean;
var
  mFormat: TFileFormat;
begin
  AText := '';
  Result := (IndexText(AFileName, FLocked) < 0) and FileExists(AFileName);
  if not Result then
  begin
    Exit;
  end;
  try
    AText := TFileEncoding.Decode(TFileEncoding.ReadAllBytes(AFileName), mFormat);
    FFormats.AddOrSetValue(AFileName, mFormat);
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

function TBulkFixOtherReader.Reader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := Read(AFileName, AText);
    end;
end;

procedure TBulkFixOtherReader.Lock(const AFile: TBulkFixFile);
var
  mOther: TBulkFixOtherFile;
begin
  for mOther in AFile.Others do
  begin
    FLocked := FLocked + [mOther.FileName];
  end;
end;

function TBulkFixOtherReader.TryGetFormat(const AFileName: string; out AFormat: TFileFormat): Boolean;
begin
  Result := FFormats.TryGetValue(AFileName, AFormat);
end;

/// <summary>Zeile "Übersprungen: …"; '' ohne übersprungene Treffer.</summary>
function SkippedLine(const ASkipped: TBulkFixSkipCounts): string;
begin
  Result := '';
  if ASkipped[TBulkFixSkip.Confidence] + ASkipped[TBulkFixSkip.Unsafe] + ASkipped[TBulkFixSkip.Conflict] +
    ASkipped[TBulkFixSkip.NoFix] > 0 then
  begin
    Result := cTexts[TBulkFixText.Skipped].Fmt(
      [ASkipped[TBulkFixSkip.Confidence], ASkipped[TBulkFixSkip.Unsafe], ASkipped[TBulkFixSkip.Conflict],
      ASkipped[TBulkFixSkip.NoFix]]);
  end;
end;

/// <summary>Zeile "Kreis in n Dateien: …"; '' ohne Kreis (#2612).</summary>
function CycleLine(const AFiles: TArray<TBulkFixFile>): string;
var
  mFile: TBulkFixFile;
  mItems: TArray<string>;
begin
  mItems := nil;
  for mFile in AFiles do
  begin
    if mFile.Cycle <> '' then
    begin
      mItems := mItems + [Format('%s (%s)', [mFile.Cycle, mFile.FileName])];
    end;
  end;
  Result := '';
  if Length(mItems) = 1 then
  begin
    Result := cTexts[TBulkFixText.CycleOne].Fmt([mItems[0]]);
  end
  else if Length(mItems) > 1 then
  begin
    Result := cTexts[TBulkFixText.CycleMany].Fmt([Length(mItems), string.Join(', ', mItems)]);
  end;
end;

/// <summary>Summen über alle geänderten Dateien: Korrekturen je Regel (nach Kennung sortiert), Übersprungene
/// über alle Dateien.</summary>
procedure AddTotals(const AFiles: TArray<TBulkFixFile>; var ATotals: TArray<TBulkFixRuleCount>;
  var ASkipped: TBulkFixSkipCounts; out AChanged: Integer);
var
  mFile: TBulkFixFile;
  mCount: TBulkFixRuleCount;
  mSkip: TBulkFixSkip;
begin
  AChanged := 0;
  for mFile in AFiles do
  begin
    for mSkip := Low(TBulkFixSkip) to High(TBulkFixSkip) do
    begin
      Inc(ASkipped[mSkip], mFile.Skipped[mSkip]);
    end;
    if mFile.Changed then
    begin
      Inc(AChanged);
      for mCount in mFile.Applied do
      begin
        CountRule(ATotals, mCount.RuleId, mCount.Count);
      end;
    end;
  end;
  // Kennungen sind eindeutig: Die Reihenfolge steht fest, obwohl Sort nicht stabil ist.
  TArray.Sort<TBulkFixRuleCount>(ATotals, TComparer<TBulkFixRuleCount>.Construct(
    function(const A, B: TBulkFixRuleCount): Integer
    begin
      Result := CompareText(A.RuleId, B.RuleId);
    end));
end;

/// <summary>Zeilen zu Treffern ohne Korrektur mit Meldung: Sie nennt oft die Regel, die es korrigieren kann
/// (Handtest 08.12.2026); höchstens cMaxNoFixMessages, dazu die Zahl der weiteren.</summary>
function NoFixLines(const AFiles: TArray<TBulkFixFile>): TArray<string>;
var
  mFile: TBulkFixFile;
  mMessage: string;
  mShown: Integer;
begin
  Result := nil;
  mShown := 0;
  for mFile in AFiles do
  begin
    for mMessage in mFile.NoFixMessages do
    begin
      if mShown < cMaxNoFixMessages then
      begin
        Result := Result + [cTexts[TBulkFixText.NoFixMessage].Fmt([mFile.FileName, mMessage])];
      end;
      Inc(mShown);
    end;
  end;
  if mShown > cMaxNoFixMessages then
  begin
    Result := Result + [cTexts[TBulkFixText.MoreNoFix].Fmt([mShown - cMaxNoFixMessages])];
  end;
end;

class function TBulkFix.Summary(const AFiles: TArray<TBulkFixFile>; ADryRun: Boolean; const ALineBreak: string):
  string;
var
  mFile: TBulkFixFile;
  mTotals: TArray<TBulkFixRuleCount>;
  mTotal: TBulkFixRuleCount;
  mSkipped: TBulkFixSkipCounts;
  mChanged, mFixes: Integer;
  mLines: TArray<string>;
begin
  mSkipped := Default(TBulkFixSkipCounts);
  mTotals := nil;
  AddTotals(AFiles, mTotals, mSkipped, mChanged);
  mFixes := 0;
  for mTotal in mTotals do
  begin
    Inc(mFixes, mTotal.Count);
  end;
  if ADryRun then
  begin
    mLines := [cTexts[TBulkFixText.Preview].Fmt([mFixes, mChanged])];
  end
  else
  begin
    mLines := [cTexts[TBulkFixText.Written].Fmt([mFixes, mChanged])];
  end;
  for mTotal in mTotals do
  begin
    mLines := mLines + [Format('  %s: %d', [mTotal.RuleId, mTotal.Count])];
  end;
  if SkippedLine(mSkipped) <> '' then
  begin
    mLines := mLines + [SkippedLine(mSkipped)];
  end;
  mLines := mLines + NoFixLines(AFiles);
  if CycleLine(AFiles) <> '' then
  begin
    mLines := mLines + [CycleLine(AFiles)];
  end;
  for mFile in AFiles do
  begin
    if mFile.Rejected then
    begin
      mLines := mLines + [cTexts[TBulkFixText.Discarded].Fmt([mFile.FileName])];
    end;
  end;
  Result := string.Join(ALineBreak, mLines);
end;

class function TBulkFix.SyntaxErrorsWith(const ASource: TPascalSource): TBulkFixSyntaxErrors;
begin
  Result :=
    function(const AText: string): Integer
    var
      mProcessed: TPreprocessorResult;
      mTree: TSyntaxTree;
    begin
      mTree := TSyntaxTreeCache.ParseActive(AText, TPascalPreprocessor.SourceOptions(ASource), nil, mProcessed);
      try
        Result := Length(mTree.Diagnostics);
      finally
        mTree.Free;
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.BulkFix', cTexts);

end.
