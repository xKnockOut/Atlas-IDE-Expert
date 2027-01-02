/// <summary>Schreibende MCP-Werkzeuge: Umbenennen, Code-Aktionen, Sammelkorrektur und Dateien schreiben.</summary>
/// <remarks>
/// Schreibende MCP-Werkzeuge (#61) nach den Regeln aus #99:
///   rename_symbol      Symbol an Datei:Zeile:Spalte umbenennen, samt .dfm/.fmx
///                      und automatisch benannter Ereignis-Handler (#30)
///   apply_code_action  Korrektur eines Regeltreffers in einer Zeile anwenden
///   fix_findings       Sammelkorrektur (#1352): sichere Korrekturen ausgewählter
///                      Regeln in einer Datei oder im ganzen Projekt (BulkFix);
///                      im Editor ungespeicherte Dateien bleiben unberührt und
///                      werden genannt, in der IDE offene gehen über das Plugin
///                      als ein Rückgängig-Schritt je Datei (#397)
///   format_code        Datei oder geplanten Text nach den Formatregeln des
///                      Projekts formatieren (#1358), ganz oder einen Zeilenbereich
/// Dateien mit ungelösten Merge-Konflikten lehnen alle Werkzeuge ab, auch in der Vorschau: Umbauten und Formatierer
/// kennen nur die eigene Fassung. Ausgenommen sind die Korrekturen der Regeln, die einen Konflikt auflösen oder nicht
/// anfassen (Rules.Internals.Conflicts).
/// ApplyChanges nimmt außer Edits auch neue und zu löschende Dateien an (refactor,
/// #2150): Neue Dateien entstehen vor den Edits und verschwinden wieder, wenn das
/// Schreiben scheitert; gelöscht wird zuletzt, ein Fehler dabei steht im Bericht.
/// dryRun (Vorgabe true) liefert nur den Diff und schreibt nichts. Mit
/// dryRun=false wird atomar geschrieben: alle neuen Texte werden vorher
/// berechnet; hat sich eine Datei seit dem Lesen geändert oder ist sie im Editor
/// ungespeichert geändert (Liste des IDE-Plugins), bricht der Aufruf ohne
/// Änderung ab; scheitert das Schreiben einer Datei, werden die schon
/// geschriebenen zurückgesetzt. Geänderte Dateien gehen ins Protokoll (Audit).
/// Zurückhalten (#2605): Ist HoldText gesetzt, bricht eine im Editor ungespeichert geänderte Datei den Aufruf nicht
/// mehr ab. Ihre Änderung geht an die IDE, die sie zurückhält, bis der Benutzer entscheidet; der Bericht nennt sie
/// unter „wartet in der IDE“, und der Assistent soll sie nicht erneut senden. Erst werden alle solchen Dateien an die
/// IDE gegeben (lehnt sie die erste ab, ist nichts geändert), dann die übrigen geschrieben. Zu löschende Dateien mit
/// ungespeicherten Änderungen brechen weiter ab.
/// apply_code_action prüft über AScope.Checks mit den Symbolen des Projekts (#860)
/// und mit Symbolindex und Projektdiensten (#1112) wie der Server.
/// rename_symbol ändert nur sichere Stellen (#1119); erschlossene nennt der
/// Bericht unter „Nicht geändert, bitte prüfen“.
/// Rückfragen (#2620, mcp.confirm, Weg über TMcpConfirm): Mit dryRun=false fragt rename_symbol bei
/// erschlossenen Stellen, ob auch sie umbenannt werden sollen, und fix_findings vor dem Schreiben in cConfirmFiles oder
/// mehr Dateien. Ohne Weg zum Menschen wie bisher; ohne Antwort der vorsichtige Ausgang (nur sichere Stellen bzw. nur
/// Vorschau).
/// format_code schreibt über denselben Weg (offene Dateien über das Plugin als
/// ein Rückgängig-Schritt, #397); mit Text statt Datei liefert es nur den
/// formatierten Text. Dateien mit Syntaxfehlern formatiert es nicht. Die
/// Zeilenenden der Datei bleiben dabei; format.endOfLine setzt --format-write um.
/// Geschützte Dateien (assistants.protected, #2608): Trifft eine Änderung eine davon, schreibt der Aufruf nichts und
/// nennt Grund und richtigen Weg; die Vorschau nennt sie schon.
/// Nach dem Schreiben hängt AfterWrite die neuen und behobenen Befunde der geänderten Dateien an (#2603,
/// TMcpEditEvaluation); dryRun und abgelehnte Änderungen bekommen den Abschnitt nicht.</remarks>
unit Mcp.Internals.EditTools;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.CodeActions.Contract,
  Mcp.Internals.RuleScope,
  Mcp.Contract.BulkFix,
  Mcp.Contract.Extract,
  Mcp.Contract.Formatting,
  Mcp.Internals.Confirm,
  Atlas.Common.Semantics.References;

type
  TMcpFileEdit = record
    FileName: string;
    Range: TTextRange;
    NewText: string;
    /// <summary>Änderung von AFileName: ARange wird durch ANewText ersetzt.</summary>
    class function Create(const AFileName: string; const ARange: TTextRange;
      const ANewText: string): TMcpFileEdit; static;
  end;

  /// <summary>Neue Datei mit ihrem Inhalt (refactor, #2150).</summary>
  TMcpNewFile = record
    FileName: string;
    Text: string;
    /// <summary>Neue Datei AFileName mit dem Text AText.</summary>
    class function Create(const AFileName, AText: string): TMcpNewFile; static;
  end;

  /// <summary>Was ein Werkzeug an Dateien ändert: Edits in vorhandenen und neuen Dateien, neue und zu löschende
  /// Dateien (#2150).</summary>
  TMcpFileChanges = record
    Edits: TArray<TMcpFileEdit>;
    Created: TArray<TMcpNewFile>;
    Deleted: TArray<string>;
    /// <summary>Korrektur einer Prüfregel: Sie löst einen Merge-Konflikt auf oder fasst ihn nicht an
    /// (Rules.Internals.Conflicts) und darf deshalb in Dateien mit Konfliktmarken schreiben.</summary>
    RuleFix: Boolean;
    /// <summary>Zahl der Änderungen: Edits, neue und gelöschte Dateien.</summary>
    function Count: Integer;
  end;

  /// <summary>Geplante Dateiänderungen von ApplyChanges: vorhandene Dateien mit altem und neuem Text, neue Dateien
  /// mit ihrem Inhalt samt Edits, zu löschende Dateien mit ihrem Text; NotDeleted nennt nach dem Schreiben, was sich
  /// nicht löschen ließ.</summary>
  TMcpChangePlan = record
    Names: TArray<string>;
    OldTexts: TArray<string>;
    NewTexts: TArray<string>;
    Created: TArray<TMcpNewFile>;
    Deleted: TArray<string>;
    DeletedTexts: TArray<string>;
    NotDeleted: TArray<string>;
    /// <summary>Dateien, deren Änderung die IDE zurückhält (#2605); nicht geschrieben.</summary>
    Held: TArray<string>;
  end;

  /// <summary>Schreibt AText nach AFileName (Kodierung und Zeilenenden erhalten); Fehler als Exception.</summary>
  TMcpWriteText = reference to procedure(const AFileName, AText: string);
  /// <summary>Löscht AFileName; False mit dem Grund in AError, wenn es nicht geht.</summary>
  TMcpDeleteFile = reference to function(const AFileName: string; out AError: string): Boolean;

  /// <summary>Neue Dateien anlegen und Dateien löschen (#2150); nicht gesetzt: neue bzw. zu löschende Dateien sind
  /// ein Werkzeugfehler.</summary>
  TMcpFileOperations = record
    CreateFile: TMcpWriteText;
    DeleteFile: TMcpDeleteFile;
    /// <summary>Legt AFiles an; scheitert eine, werden die schon angelegten wieder gelöscht.</summary>
    procedure CreateAll(const AFiles: TArray<TMcpNewFile>);
    /// <summary>Löscht die ersten ACount von AFiles, soweit es geht (Aufräumen nach einem Fehler).</summary>
    procedure RemoveCreated(const AFiles: TArray<TMcpNewFile>; ACount: Integer);
    /// <summary>Löscht ANames; liefert die, die sich nicht löschen ließen, mit Grund.</summary>
    function DeleteAll(const ANames: TArray<string>): TArray<string>;
  end;
  /// <summary>Im Editor ungespeichert geänderte Dateien (IDE-Plugin); leer ohne Editor.</summary>
  TMcpDirtyFiles = reference to function: TArray<string>;
  /// <summary>Ausgang von TMcpHoldText: gleich angewendet, in der IDE zurückgehalten oder abgelehnt.</summary>
{$SCOPEDENUMS ON}
  TMcpHoldResult = (Applied, Held, Refused);
{$SCOPEDENUMS OFF}
  /// <summary>Änderung einer im Editor ungespeichert geänderten Datei von AExpected (Platte) nach AText an die IDE
  /// geben, die sie zurückhält (#2605); bei Refused der Grund in AReason.</summary>
  TMcpHoldText = reference to function(const AFileName, AExpected, AText: string; out AReason: string):
    TMcpHoldResult;
  TMcpAudit = reference to procedure(const AText: string);
  /// <summary>Geschützte unter AFileNames mit Grund und richtigem Weg (#2608, TMcpProtectedFiles.Report); '' ohne.
  /// ADryRun: Abschnitt der Vorschau, sonst die Ablehnung.</summary>
  TMcpProtectedReport = reference to function(const AFileNames: TArray<string>; ADryRun: Boolean): string;
  /// <summary>Nach dem Schreiben von ANames (AOldTexts vorher, ANewTexts geplant) durch ATool: Abschnitt „Befunde
  /// nach der Änderung“ (#2603, IMcpEditEvaluation.Run); '' ohne.</summary>
  TMcpAfterWrite = reference to function(const ATool: string; const ANames, AOldTexts,
    ANewTexts: TArray<string>): string;

  /// <summary>Lesen und Schreiben der Quelltexte für TMcpEditTools: alles oder nichts, nicht gegen ungespeicherte
  /// Änderungen im Editor, geschützte Dateien, neue und gelöschte Dateien, Protokoll und Befunde danach.</summary>
  TMcpFileWriter = class
  private
    FReadText: TReferenceReadText;
    FWriteText: TMcpWriteText;
    FFiles: TMcpFileOperations;
    FDirtyFiles: TMcpDirtyFiles;
    FHoldText: TMcpHoldText;
    FAudit: TMcpAudit;
    FProtectedReport: TMcpProtectedReport;
    FAfterWrite: TMcpAfterWrite;
  protected
    /// <summary>Bericht über geschützte Dateien unter ANames; '' ohne.</summary>
    function CheckProtected(const ANames: TArray<string>; ADryRun: Boolean): string;
    /// <summary>Befunde, die das Schreiben von ATool in ANames verändert hat; '' ohne.</summary>
    function FindingsAfterWrite(const ATool: string; const ANames, AOldTexts, ANewTexts: TArray<string>): string;
    /// <summary>Liest die alten Texte von ANames und rechnet die neuen aus den Änderungen AGroups.</summary>
    procedure ReadAll(const ANames: TArray<string>; const AGroups: TArray<TArray<TMcpFileEdit>>;
      out AOldTexts, ANewTexts: TArray<string>);
    /// <summary>Schreibt alle neuen Texte oder keinen; scheitert eine Datei, werden die geschriebenen
    /// zurückgesetzt.</summary>
    procedure WriteAll(const ATool: string; const ANames, AOldTexts, ANewTexts: TArray<string>);
    /// <summary>Bricht ab, wenn eine Datei ungespeicherte Änderungen im Editor hat und nicht gehalten wird.</summary>
    procedure EnsureWritable(const ANames, AOldTexts, AHeld: TArray<string>);
    /// <summary>Dateien unter ANames, die in der IDE offen sind und dort geändert werden.</summary>
    function HeldNames(const ANames, ADeleted: TArray<string>): TArray<string>;
    /// <summary>Übergibt die Dateien von APlan, die in der IDE offen sind, an die IDE.</summary>
    procedure HoldAll(const ATool: string; var APlan: TMcpChangePlan);
    /// <summary>Text der neuen Datei AFile mit den Änderungen AEdits; bricht ab, wenn es sie schon gibt.</summary>
    function NewFileText(const AFile: TMcpNewFile; const AEdits: TArray<TMcpFileEdit>): string;
    /// <summary>Schreibt den Plan APlan: neue, geänderte und gelöschte Dateien.</summary>
    procedure WritePlan(const ATool: string; var APlan: TMcpChangePlan);
    /// <summary>Schreibt die Ergebnisse AResults der Sammelkorrektur.</summary>
    procedure WriteFixes(const AFixRules: TArray<string>; const AResults: TArray<TMcpFixOutput>);
    /// <summary>Liest AFileName wie die Werkzeuge (offene Dateien aus dem Editor).</summary>
    function TryRead(const AFileName: string; out AText: string): Boolean;
    /// <summary>Im Editor ungespeicherte Dateien; leer ohne Editor.</summary>
    function UnsavedFiles: TArray<string>;
  public
    /// <summary>Schreiben mit dem Leser AReadText und dem Schreiber AWriteText.</summary>
    constructor Create(const AReadText: TReferenceReadText; const AWriteText: TMcpWriteText);
    /// <summary>Wendet Edits einer Datei auf AText an (von hinten nach vorn).</summary>
    class function ApplyToText(const AText: string; const AEdits: TArray<TMcpFileEdit>): string; static;
    /// <summary>Meldet dem Protokoll, dass ATool die Dateien ANames geschrieben hat; ohne Dateien nichts. Auch für
    /// Werkzeuge, die nicht über WriteAll schreiben (check_file_format).</summary>
    procedure AuditWritten(const ATool: string; const ANames: TArray<string>);
    /// <summary>Liest Dateien wie die Werkzeuge selbst (extract_method, #2054).</summary>
    property ReadText: TReferenceReadText read FReadText;
    /// <summary>Liefert die Dateien mit ungespeicherten Änderungen in der IDE.</summary>
    property DirtyFiles: TMcpDirtyFiles read FDirtyFiles write FDirtyFiles;
    /// <summary>Ungespeicherte Dateien über die IDE zurückhalten (#2605); nil = solche Dateien brechen ab.</summary>
    property HoldText: TMcpHoldText read FHoldText write FHoldText;
    /// <summary>Neue Dateien anlegen und Dateien löschen (#2150).</summary>
    property Files: TMcpFileOperations read FFiles write FFiles;
    /// <summary>Protokoll der schreibenden Aufrufe.</summary>
    property Audit: TMcpAudit read FAudit write FAudit;
    /// <summary>Geschützte Dateien (#2608); nil = keine.</summary>
    property ProtectedReport: TMcpProtectedReport read FProtectedReport write FProtectedReport;
    /// <summary>Befunde nach dem Schreiben (#2603); nil = kein Abschnitt.</summary>
    property AfterWrite: TMcpAfterWrite read FAfterWrite write FAfterWrite;
  end;

  TMcpEditTools = class(TMcpFileWriter)
  public const
    /// <summary>fix_findings fragt vor dem Schreiben in so vielen Dateien oder mehr nach (#2620).</summary>
    cConfirmFiles = 5;
  private
    FIndex: ISymbolIndex;
    FProjectFiles: TReferenceFilesProvider;
    FEnsureUnit: TEnsureUnitFunc;
    FNamespaces: TArray<string>;
    FCheckSource: TPascalSourceFunc;
    FSettingsFor: TReferenceSettingsProvider;
    FChoose: TMcpChooseFunc;
    FExtract: IMcpExtract;
    FFormatting: IMcpFormatting;
    FBulkFix: IMcpBulkFix;
    /// <summary>Rückfrage, ob auch die erschlossenen Stellen AUnchanged auf ANewName umbenannt werden sollen.</summary>
    function ConfirmInferred(const AUnchanged: TArray<TReferenceLocation>; const ANewName: string): Boolean;
    /// <summary>Rückfrage vor einer Sammelkorrektur über AFileCount Dateien; ab wenigen Dateien ohne Frage.</summary>
    function ConfirmFixes(AFileCount: Integer): Boolean;
    /// <summary>Änderungen zum Umbenennen des Symbols an AFileName:ALine:AColumn; nicht sicher geänderte Stellen in
    /// AUnchanged.</summary>
    function RenameEdits(const AFileName: string; ALine, AColumn: Integer; const ANewName: string;
      out AUnchanged: TArray<TReferenceLocation>): TArray<TMcpFileEdit>;
    /// <summary>Code-Aktionen der Regeln aus AScope in Zeile ALine von AFileName.</summary>
    function ActionsAt(const AScope: TMcpRuleScope; const AFileName: string; ALine: Integer): TArray<TCodeAction>;
    /// <summary>Eingaben der Sammelkorrektur für AFiles; Dateien, die liegen bleiben, in AUntouched.</summary>
    function FixInputs(const AScope: TMcpRuleScope; const AFiles: TArray<string>; ADryRun: Boolean;
      out AUntouched: TArray<string>): TArray<TMcpFixInput>;
    /// <summary>Bricht ab, wenn eine der Dateien ANames noch Merge-Konflikte enthält: Umbauten kennen nur die eigene
    /// Fassung.</summary>
    procedure RefuseConflicts(const ANames: TArray<string>);
  public
    /// <summary>Werkzeuge über dem Index AIndex mit Leser, Schreiber, Projektdateien und Nachladen.</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
      const AWriteText: TMcpWriteText; const AProjectFiles: TReferenceFilesProvider;
      const AEnsureUnit: TEnsureUnitFunc);
    /// <summary>Zeilen-Diff (- alt, + neu) mit Zeilennummern des alten Texts.</summary>
    class function Diff(const AFileName, AOld, ANew: string): string; static;
    /// <summary>Plant bzw. schreibt AEdits (siehe Unit-Kopf); liefert den Bericht.</summary>
    function Apply(const ATool: string; const AEdits: TArray<TMcpFileEdit>; ADryRun: Boolean): string;
    /// <summary>Wie Apply mit neuen und zu löschenden Dateien (#2150); Edits in neuen Dateien gelten für ihren
    /// Inhalt.</summary>
    function ApplyChanges(const ATool: string; const AChanges: TMcpFileChanges; ADryRun: Boolean): string;
    /// <summary>Benennt das Symbol an AFileName:ALine:AColumn in ANewName um; mit ADryRun nur die Vorschau.</summary>
    function RenameSymbol(const AFileName: string; ALine, AColumn: Integer; const ANewName: string;
      ADryRun: Boolean): string;
    /// <summary>Ohne ATitle: verfügbare Korrekturen der Zeile auflisten, nichts ändern.</summary>
    function ApplyCodeAction(const AScope: TMcpRuleScope; const AFileName: string; ALine: Integer;
      const ATitle: string; ADryRun: Boolean): string;
    /// <summary>fix_findings (#1352): sichere Korrekturen von AFixRules ("all" = alle) in AFiles; AMinConfidence ''
    /// = fix.minConfidence, sonst nur höher. Liefert Zusammenfassung und Diff.</summary>
    function FixFindings(const AScope: TMcpRuleScope; const AFiles, AFixRules: TArray<string>;
      const AMinConfidence: string; ADryRun: Boolean): string;
    /// <summary>format_code mit Text (#1358): formatiert AText (geplanter Inhalt von AFileName) nach AStyle und
    /// liefert die Abweichungen und den formatierten Text; schreibt nichts.</summary>
    function FormatCode(const AStyle: TFormatStyle; const AFileName, AText: string;
      const ALines: TMcpFormatLines): string; overload;
    /// <summary>format_code für die Datei (#1358): Vorschau als Diff bzw. mit ADryRun = False schreiben wie
    /// apply_code_action.</summary>
    function FormatCode(const AStyle: TFormatStyle; const AFileName: string; const ALines: TMcpFormatLines;
      ADryRun: Boolean): string; overload;
    /// <summary>Namespaces des Projekts für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read FNamespaces write FNamespaces;
    /// <summary>Symbole und Include-Dateien für format_code (#860); nil = Vordefinitionen (Win32).</summary>
    property CheckSource: TPascalSourceFunc read FCheckSource write FCheckSource;
    /// <summary>Einstellungen references.* (#1119); nicht gesetzt: Vorgaben.</summary>
    property SettingsFor: TReferenceSettingsProvider read FSettingsFor write FSettingsFor;
    /// <summary>„Methode extrahieren“ für extract_method (#2054); setzt der Host.</summary>
    property Extract: IMcpExtract read FExtract write FExtract;
    /// <summary>Formatierer für format_code (#1358); setzt der Host.</summary>
    property Formatting: IMcpFormatting read FFormatting write FFormatting;
    /// <summary>Sammelkorrektur für fix_findings (#1352); setzt der Host.</summary>
    property BulkFix: IMcpBulkFix read FBulkFix write FBulkFix;
    /// <summary>Rückfragen an den Menschen (#2620, TMcpConfirm); nil = nie fragen.</summary>
    property Choose: TMcpChooseFunc read FChoose write FChoose;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.Renames,
  Atlas.Common.Documents.FileBatch,
  Atlas.Common.Documents.TextChanges,
  Mcp.Contract.Errors,
  Atlas.Text.Lines,
  Atlas.Text.Diff,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  System.Generics.Collections,
  Atlas.Common.Semantics.References.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEditToolsText = (IsNotReadableNothingChanged, HasUnsavedChangesInThe, HasBeenChangedInThe, NoChanges,
    PreviewDryRunChangesInFiles, ChangesWrittenInFiles, IsNotReadable, NotChangedPleaseCheckInferred,
    ThereIsNoSymbolThat, NoFixInLineAvailable, FixesInLineApplyWith, NoFixInLine, RepeatWithDryRunFalseTo,
    NotTouchedUnsavedChangesIn, ArgumentRulesMissingRuleIds, DeviationsFromTheFormatRules, AndMore,
    NoteTheFormattingIsNot, SyntaxErrorInLineNot, NoDeviationFromTheFormat, NoDeviationFromTheFormat2,
    OnlyTheLineEndingsDiffer, Line, FormattedTextPascal, AlreadyExists, NoCreating, NoDeleting, NewFile,
    DeletedFile, NotDeleted, CreatedAndDeleted, DiffLine, DiffFromLine, HeldInIde, HeldAudit, HeldBefore,
    AskInferred, AnswerRenameAll, AnswerRenameCertain, InferredRenamedToo, AskFixes, AnswerWrite, AnswerPreview,
    FixesNotWritten, FixHeading, WrittenAudit);

const
  cTexts: array[TEditToolsText] of TAtlasText = (
    (De: '%s ist nicht lesbar; nichts geändert.'; En: '%s is not readable; nothing changed.'),
    (De: '%s hat ungespeicherte Änderungen im Editor; nichts geändert. Erst in der IDE speichern.';
     En: '%s has unsaved changes in the editor; nothing changed. Save in the IDE first.'),
    (De: '%s wurde inzwischen geändert; nichts geändert.';
     En: '%s has been changed in the meantime; nothing changed.'),
    (De: 'Keine Änderungen.'; En: 'No changes.'),
    (De: 'Vorschau (dryRun): %d Änderungen in %d Dateien, nichts geschrieben. Zum Schreiben mit dryRun=false ' +
      'wiederholen.';
     En: 'Preview (dryRun): %d changes in %d files, nothing written. Repeat with dryRun=false to write.'),
    (De: '%d Änderungen in %d Dateien geschrieben.'; En: '%d changes written in %d files.'),
    (De: '%s ist nicht lesbar'; En: '%s is not readable'),
    (De: 'Nicht geändert, bitte prüfen (%d erschlossene Stellen):';
     En: 'Not changed, please check (%d inferred places):'),
    (De: 'An dieser Stelle steht kein umbenennbares Symbol.';
     En: 'There is no symbol that can be renamed at this position.'),
    (De: 'Keine Korrektur "%s" in Zeile %d. Verfügbar:'; En: 'No fix "%s" in line %d. Available:'),
    (De: 'Korrekturen in Zeile %d (mit title anwenden):'; En: 'Fixes in line %d (apply with title):'),
    (De: 'Keine Korrektur in Zeile %d.'; En: 'No fix in line %d.'),
    (De: 'Zum Schreiben mit dryRun=false wiederholen.'; En: 'Repeat with dryRun=false to write.'),
    (De: 'Nicht angefasst (ungespeicherte Änderungen im Editor): %s';
     En: 'Not touched (unsaved changes in the editor): %s'),
    (De: 'Argument "rules" fehlt: Regelkennungen oder "all"'; En: 'Argument "rules" missing: rule ids or "all"'),
    (De: '%s: %d Abweichungen von den Formatregeln'; En: '%s: %d deviations from the format rules'),
    (De: '- … und %d weitere'; En: '- … and %d more'),
    (De: 'Hinweis: Die Formatierung ist nicht stabil, ein zweiter Lauf ändert erneut.';
     En: 'Note: the formatting is not stable, a second run changes it again.'),
    (De: '%s: Syntaxfehler in Zeile %d, nicht formatiert: %s'; En: '%s: syntax error in line %d, not formatted: %s'),
    (De: 'Keine Abweichung von den Formatregeln; der Text bleibt, wie er ist.';
     En: 'No deviation from the format rules; the text stays as it is.'),
    (De: '%s: keine Abweichung von den Formatregeln.'; En: '%s: no deviation from the format rules.'),
    (De: 'Nur die Zeilenenden weichen ab (format.endOfLine); format_code ändert sie nicht, dafür AtlasServer --check ' +
      '<Datei> --format-write verwenden.';
     En: 'Only the line endings differ (format.endOfLine); format_code does not change them, use AtlasServer --check ' +
      '<file> --format-write for that.'),
    (De: '- Zeile %d: %s'; En: '- Line %d: %s'),
    (De: 'Formatierter Text:' + sLineBreak + '```pascal' + sLineBreak + '%s' + sLineBreak + '```';
     En: 'Formatted text:' + sLineBreak + '```pascal' + sLineBreak + '%s' + sLineBreak + '```'),
    (De: '%s gibt es schon; nichts geändert.'; En: '%s already exists; nothing changed.'),
    (De: 'Neue Dateien lassen sich hier nicht anlegen; nichts geändert.';
     En: 'New files cannot be created here; nothing changed.'),
    (De: 'Dateien lassen sich hier nicht löschen; nichts geändert.';
     En: 'Files cannot be deleted here; nothing changed.'),
    (De: '%s (neue Datei)'; En: '%s (new file)'),
    (De: '--- %s (wird gelöscht)'; En: '--- %s (is deleted)'),
    (De: 'Nicht gelöscht: %s'; En: 'Not deleted: %s'),
    (De: 'MCP %s hat %d Dateien angelegt und %d gelöscht'; En: 'MCP %s created %d files and deleted %d'),
    (De: 'Zeile %d:'; En: 'Line %d:'),
    (De: 'ab Zeile %d:'; En: 'from line %d:'),
    (De: 'Wartet in der IDE auf den Benutzer (ungespeicherte Änderungen im Editor), nicht erneut senden: %s';
     En: 'Waiting in the IDE for the user (unsaved changes in the editor), do not send again: %s'),
    (De: 'MCP %s wartet in der IDE: %s'; En: 'MCP %s is waiting in the IDE: %s'),
    (De: '%s (In der IDE warten schon: %s)'; En: '%s (Already waiting in the IDE: %s)'),
    (De: 'Umbenennen in %s: %d Stellen sind nur erschlossen (etwa über ein Interface oder in einem inaktiven ' +
      'Zweig). Auch diese umbenennen?';
     En: 'Rename to %s: %d places are only inferred (for example via an interface or in an inactive branch). ' +
      'Rename these too?'),
    (De: 'Alle umbenennen'; En: 'Rename all'),
    (De: 'Nur sichere Stellen'; En: 'Certain places only'),
    (De: 'Auf Rückfrage auch %d erschlossene Stellen umbenannt.'; En: 'Also renamed %d inferred places after asking.'),
    (De: 'fix_findings möchte Korrekturen in %d Dateien schreiben. Schreiben?';
     En: 'fix_findings wants to write fixes in %d files. Write?'),
    (De: 'Schreiben'; En: 'Write'),
    (De: 'Nur Vorschau'; En: 'Preview only'),
    (De: 'Auf Rückfrage nichts geschrieben (nur Vorschau).'; En: 'Nothing written after asking (preview only).'),
    (De: 'Korrektur: %s'; En: 'Fix: %s'),
    (De: 'MCP %s hat geschrieben: %s'; En: 'MCP %s has written: %s'));

{$SCOPEDENUMS OFF}

{ TMcpFileEdit }

class function TMcpFileEdit.Create(const AFileName: string; const ARange: TTextRange;
  const ANewText: string): TMcpFileEdit;
begin
  Result.FileName := AFileName;
  Result.Range := ARange;
  Result.NewText := ANewText;
end;

{ TMcpNewFile }

class function TMcpNewFile.Create(const AFileName, AText: string): TMcpNewFile;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
end;

{ TMcpFileChanges }

function TMcpFileChanges.Count: Integer;
begin
  Result := Length(Edits) + Length(Created) + Length(Deleted);
end;

{ TMcpFileOperations }

procedure TMcpFileOperations.CreateAll(const AFiles: TArray<TMcpNewFile>);
var
  mIndex: Integer;
begin
  if AFiles = nil then
  begin
    Exit;
  end;
  if not Assigned(CreateFile) then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.NoCreating].Text);
  end;
  for mIndex := 0 to High(AFiles) do
  begin
    try
      CreateFile(AFiles[mIndex].FileName, AFiles[mIndex].Text);
    except
      RemoveCreated(AFiles, mIndex);
      raise;
    end;
  end;
end;

procedure TMcpFileOperations.RemoveCreated(const AFiles: TArray<TMcpNewFile>; ACount: Integer);
var
  mIndex: Integer;
  mError: string;
begin
  // Was sich nicht löschen lässt, bleibt; der ursprüngliche Fehler zählt.
  if not Assigned(DeleteFile) then
  begin
    Exit;
  end;
  for mIndex := 0 to ACount - 1 do
  begin
    DeleteFile(AFiles[mIndex].FileName, mError);
  end;
end;

function TMcpFileOperations.DeleteAll(const ANames: TArray<string>): TArray<string>;
var
  mName, mError: string;
begin
  Result := nil;
  if ANames = nil then
  begin
    Exit;
  end;
  if not Assigned(DeleteFile) then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.NoDeleting].Text);
  end;
  for mName in ANames do
  begin
    if not DeleteFile(mName, mError) then
    begin
      Result := Result + [Format('%s (%s)', [mName, mError])];
    end;
  end;
end;

/// <summary>Edits je Datei in der Reihenfolge des ersten Auftretens; ANames die Dateien dazu.</summary>
function GroupByFile(const AEdits: TArray<TMcpFileEdit>; out ANames: TArray<string>): TArray<TArray<TMcpFileEdit>>;
var
  mPositions: TDictionary<string, Integer>;
  mEdit: TMcpFileEdit;
  mPosition: Integer;
begin
  Result := nil;
  ANames := nil;
  mPositions := TDictionary<string, Integer>.Create;
  try
    for mEdit in AEdits do
    begin
      if not mPositions.TryGetValue(TPathKeys.KeyOf(mEdit.FileName), mPosition) then
      begin
        mPosition := Length(ANames);
        mPositions.Add(TPathKeys.KeyOf(mEdit.FileName), mPosition);
        ANames := ANames + [mEdit.FileName];
        SetLength(Result, mPosition + 1);
      end;
      Result[mPosition] := Result[mPosition] + [mEdit];
    end;
  finally
    mPositions.Free;
  end;
end;

function EditsOutside(const AEdits: TArray<TMcpFileEdit>; const AFiles: TArray<string>): TArray<TMcpFileEdit>;
var
  mEdit: TMcpFileEdit;
begin
  Result := nil;
  for mEdit in AEdits do
  begin
    if not MatchText(mEdit.FileName, AFiles) then
    begin
      Result := Result + [mEdit];
    end;
  end;
end;

/// <summary>Edits in der Datei AFileName.</summary>
function EditsIn(const AEdits: TArray<TMcpFileEdit>; const AFileName: string): TArray<TMcpFileEdit>;
var
  mEdit: TMcpFileEdit;
begin
  Result := nil;
  for mEdit in AEdits do
  begin
    if TPathKeys.Same(mEdit.FileName, AFileName) then
    begin
      Result := Result + [mEdit];
    end;
  end;
end;

{ TMcpFileWriter }

constructor TMcpFileWriter.Create(const AReadText: TReferenceReadText; const AWriteText: TMcpWriteText);
begin
  inherited Create;
  FReadText := AReadText;
  FWriteText := AWriteText;
end;

function TMcpFileWriter.CheckProtected(const ANames: TArray<string>; ADryRun: Boolean): string;
begin
  Result := '';
  if Assigned(FProtectedReport) then
  begin
    Result := FProtectedReport(ANames, ADryRun);
  end;
  // Ohne dryRun ist die Ablehnung der Fehler des Aufrufs: nichts wird geschrieben, auch keine andere Datei.
  if not ADryRun and (Result <> '') then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

function TMcpFileWriter.FindingsAfterWrite(const ATool: string; const ANames, AOldTexts,
  ANewTexts: TArray<string>): string;
begin
  Result := '';
  if Assigned(FAfterWrite) then
  begin
    Result := FAfterWrite(ATool, ANames, AOldTexts, ANewTexts);
  end;
  if Result <> '' then
  begin
    Result := sLineBreak + sLineBreak + Result;
  end;
end;

procedure TMcpFileWriter.ReadAll(const ANames: TArray<string>; const AGroups: TArray<TArray<TMcpFileEdit>>;
  out AOldTexts, ANewTexts: TArray<string>);
var
  mIndex: Integer;
begin
  SetLength(AOldTexts, Length(ANames));
  SetLength(ANewTexts, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    if not FReadText(ANames[mIndex], AOldTexts[mIndex]) then
    begin
      raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.IsNotReadableNothingChanged].Text, [ANames[mIndex]]);
    end;
    ANewTexts[mIndex] := ApplyToText(AOldTexts[mIndex], AGroups[mIndex]);
  end;
end;

procedure TMcpFileWriter.WriteAll(const ATool: string; const ANames, AOldTexts, ANewTexts: TArray<string>);
begin
  // Alles oder nichts: Scheitert eine Datei, setzt TFileBatch die schon geschriebenen zurück.
  try
    TFileBatch.WriteAll(ANames, AOldTexts, ANewTexts,
      procedure(const AFileName, AText: string)
      begin
        FWriteText(AFileName, AText);
      end);
  except
    on E: EFileBatchWrite do
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
  end;
  AuditWritten(ATool, ANames);
end;

procedure TMcpFileWriter.AuditWritten(const ATool: string; const ANames: TArray<string>);
begin
  if Assigned(FAudit) and (ANames <> nil) then
  begin
    FAudit(cTexts[TEditToolsText.WrittenAudit].Fmt([ATool, TLogMarks.Path(string.Join(', ', ANames))]));
  end;
end;

procedure TMcpFileWriter.EnsureWritable(const ANames, AOldTexts, AHeld: TArray<string>);
var
  mDirty, mCurrent: string;
  mIndex: Integer;
begin
  // Keine Kollision mit ungespeicherten Änderungen im Editor; was die IDE zurückhält (#2605), kollidiert nicht.
  if Assigned(FDirtyFiles) then
  begin
    for mDirty in FDirtyFiles() do
    begin
      if MatchText(mDirty, ANames) and not MatchText(mDirty, AHeld) then
      begin
        raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.HasUnsavedChangesInThe].Text, [mDirty]);
      end;
    end;
  end;
  // Seit dem Lesen geändert? Dann nichts schreiben.
  for mIndex := 0 to High(ANames) do
  begin
    if not FReadText(ANames[mIndex], mCurrent) or (mCurrent <> AOldTexts[mIndex]) then
    begin
      raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.HasBeenChangedInThe].Text, [ANames[mIndex]]);
    end;
  end;
end;

function TMcpFileWriter.NewFileText(const AFile: TMcpNewFile; const AEdits: TArray<TMcpFileEdit>): string;
var
  mExisting: string;
begin
  if FReadText(AFile.FileName, mExisting) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.AlreadyExists].Text, [AFile.FileName]);
  end;
  Result := ApplyToText(AFile.Text, EditsIn(AEdits, AFile.FileName));
end;

function TMcpFileWriter.HeldNames(const ANames, ADeleted: TArray<string>): TArray<string>;
var
  mDirty: string;
begin
  Result := nil;
  if not Assigned(FHoldText) or not Assigned(FDirtyFiles) then
  begin
    Exit;
  end;
  for mDirty in FDirtyFiles() do
  begin
    // Löschen lässt sich nicht zurückhalten; das bricht weiter in EnsureWritable ab.
    if MatchText(mDirty, ANames) and not MatchText(mDirty, ADeleted) and not MatchText(mDirty, Result) then
    begin
      Result := Result + [ANames[IndexText(mDirty, ANames)]];
    end;
  end;
end;

procedure TMcpFileWriter.HoldAll(const ATool: string; var APlan: TMcpChangePlan);
var
  mName, mReason: string;
  mIndex: Integer;
  mHeld: TArray<string>;
begin
  mHeld := nil;
  // HeldNames füllt Held nur mit FHoldText; die Prüfung hier schützt auch andere Aufrufer.
  if not Assigned(FHoldText) then
  begin
    APlan.Held := nil;
    Exit;
  end;
  for mName in APlan.Held do
  begin
    mIndex := IndexText(mName, APlan.Names);
    case FHoldText(mName, APlan.OldTexts[mIndex], APlan.NewTexts[mIndex], mReason) of
      TMcpHoldResult.Held:
        mHeld := mHeld + [mName];
      TMcpHoldResult.Refused:
        begin
          if mHeld <> nil then
          begin
            mReason := cTexts[TEditToolsText.HeldBefore].Fmt([mReason, string.Join(', ', mHeld)]);
          end;
          raise EMcpToolError.Create(mReason);
        end;
    end;
  end;
  // Gleich angewendet (der Puffer stimmte doch mit der Platte überein) zählt wie geschrieben.
  APlan.Held := mHeld;
  if Assigned(FAudit) and (mHeld <> nil) then
  begin
    FAudit(cTexts[TEditToolsText.HeldAudit].Fmt([ATool, TLogMarks.Path(string.Join(', ', mHeld))]));
  end;
end;

/// <summary>Teil von ANames, AOldTexts und ANewTexts ohne die Dateien in AHeld.</summary>
procedure WithoutHeld(const AHeld: TArray<string>; var ANames, AOldTexts, ANewTexts: TArray<string>);
var
  mIndex: Integer;
  mNames, mOld, mNew: TArray<string>;
begin
  if AHeld = nil then
  begin
    Exit;
  end;
  mNames := nil;
  mOld := nil;
  mNew := nil;
  for mIndex := 0 to High(ANames) do
  begin
    if not MatchText(ANames[mIndex], AHeld) then
    begin
      mNames := mNames + [ANames[mIndex]];
      mOld := mOld + [AOldTexts[mIndex]];
      mNew := mNew + [ANewTexts[mIndex]];
    end;
  end;
  ANames := mNames;
  AOldTexts := mOld;
  ANewTexts := mNew;
end;

procedure TMcpFileWriter.WritePlan(const ATool: string; var APlan: TMcpChangePlan);
var
  mNames, mOldTexts, mNewTexts: TArray<string>;
begin
  if (APlan.Created <> nil) and not Assigned(FFiles.CreateFile) then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.NoCreating].Text);
  end;
  if (APlan.Deleted <> nil) and not Assigned(FFiles.DeleteFile) then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.NoDeleting].Text);
  end;
  APlan.Held := HeldNames(APlan.Names, APlan.Deleted);
  EnsureWritable(APlan.Names + APlan.Deleted, APlan.OldTexts + APlan.DeletedTexts, APlan.Held);
  // Zuerst an die IDE: Lehnt sie ab, ist noch nichts geschrieben.
  HoldAll(ATool, APlan);
  mNames := APlan.Names;
  mOldTexts := APlan.OldTexts;
  mNewTexts := APlan.NewTexts;
  WithoutHeld(APlan.Held, mNames, mOldTexts, mNewTexts);
  try
    FFiles.CreateAll(APlan.Created);
    try
      if mNames <> nil then
      begin
        WriteAll(ATool, mNames, mOldTexts, mNewTexts);
      end;
    except
      FFiles.RemoveCreated(APlan.Created, Length(APlan.Created));
      raise;
    end;
  except
    on E: EMcpToolError do
    begin
      if APlan.Held <> nil then
      begin
        Exception.RaiseOuterException(EMcpToolError.Create(cTexts[TEditToolsText.HeldBefore].Fmt([E.Message,
          string.Join(', ', APlan.Held)])));
      end;
      raise;
    end;
  end;
  APlan.NotDeleted := FFiles.DeleteAll(APlan.Deleted);
  if Assigned(FAudit) and ((APlan.Created <> nil) or (APlan.Deleted <> nil)) then
  begin
    FAudit(cTexts[TEditToolsText.CreatedAndDeleted].Fmt([ATool, Length(APlan.Created),
      Length(APlan.Deleted) - Length(APlan.NotDeleted)]));
  end;
end;

procedure TMcpFileWriter.WriteFixes(const AFixRules: TArray<string>; const AResults: TArray<TMcpFixOutput>);
var
  mResult: TMcpFixOutput;
  mCurrent: string;
  mNames, mOldTexts, mNewTexts: TArray<string>;
begin
  // Seit dem Lesen geändert? Dann nichts schreiben.
  mNames := nil;
  mOldTexts := nil;
  mNewTexts := nil;
  for mResult in AResults do
  begin
    if mResult.Changed and (not FReadText(mResult.FileName, mCurrent) or (mCurrent <> mResult.OldText)) then
    begin
      raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.HasBeenChangedInThe].Text, [mResult.FileName]);
    end;
    if mResult.Changed then
    begin
      mNames := mNames + [mResult.FileName];
      mOldTexts := mOldTexts + [mResult.OldText];
      mNewTexts := mNewTexts + [mResult.NewText];
    end;
  end;
  try
    TFileBatch.WriteAll(mNames, mOldTexts, mNewTexts,
      procedure(const AFileName, AText: string)
      begin
        FWriteText(AFileName, AText);
      end);
  except
    on E: EFileBatchWrite do
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
  end;
  AuditWritten(Format('fix_findings (%s)', [string.Join(', ', AFixRules)]), mNames);
end;

function TMcpFileWriter.TryRead(const AFileName: string; out AText: string): Boolean;
begin
  Result := FReadText(AFileName, AText);
end;

function TMcpFileWriter.UnsavedFiles: TArray<string>;
begin
  Result := nil;
  if Assigned(FDirtyFiles) then
  begin
    Result := FDirtyFiles();
  end;
end;

class function TMcpFileWriter.ApplyToText(const AText: string; const AEdits: TArray<TMcpFileEdit>): string;
var
  mSorted: TArray<TMcpFileEdit>;
  mEdit: TMcpFileEdit;
  mStartOffset, mEndOffset: Integer;
  mLines: TLineTable;
begin
  mSorted := Copy(AEdits);
  TArray.Sort<TMcpFileEdit>(mSorted, TComparer<TMcpFileEdit>.Construct(
    function(const A, B: TMcpFileEdit): Integer
    begin
      Result := B.Range.StartPos.Line - A.Range.StartPos.Line;
      if Result = 0 then
      begin
        Result := B.Range.StartPos.Character - A.Range.StartPos.Character;
      end;
    end));
  Result := AText;
  for mEdit in mSorted do
  begin
    // Zeilen wie LSP (CRLF, LF, CR); Zeichen hinter dem Zeilenende zählen als Zeilenende.
    mLines := TLineTable.Build(Result);
    mStartOffset := mLines.OffsetAt(mEdit.Range.StartPos);
    mEndOffset := mLines.OffsetAt(mEdit.Range.EndPos);
    Result := Copy(Result, 1, mStartOffset) + mEdit.NewText + Copy(Result, mEndOffset + 1, MaxInt);
  end;
end;

{ TMcpEditTools }

constructor TMcpEditTools.Create(const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const AWriteText: TMcpWriteText; const AProjectFiles: TReferenceFilesProvider;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AReadText, AWriteText);
  FIndex := AIndex;
  FProjectFiles := AProjectFiles;
  FEnsureUnit := AEnsureUnit;
end;

function TMcpEditTools.RenameEdits(const AFileName: string; ALine, AColumn: Integer; const ANewName: string;
  out AUnchanged: TArray<TReferenceLocation>): TArray<TMcpFileEdit>;
var
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mRenames: TArray<TRenameEdit>;
  mRename: TRenameEdit;
  mSettings: TReferenceSettings;
begin
  if not TryRead(AFileName, mText) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.IsNotReadable].Text, [AFileName]);
  end;
  mSettings := TReferenceSettings.Default;
  if Assigned(FSettingsFor) then
  begin
    mSettings := FSettingsFor(TDocumentUris.FromPath(AFileName));
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
    try
      mResolver.Namespaces := FNamespaces;
      try
        mRenames := TRenames.Edits(mResolver, FIndex, mTree, TReferenceSearch.Create(AFileName,
          TTextPosition.Create(ALine - 1, AColumn - 1), True, FProjectFiles(), ReadText, FCheckSource),
          TRenameRequest.Create(ANewName, True, mSettings, nil), AUnchanged);
      except
        on E: EJsonRpcError do
          Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
      end;
    finally
      mResolver.Free;
    end;
  finally
    mTree.Free;
  end;
  Result := nil;
  for mRename in mRenames do
  begin
    Result := Result + [TMcpFileEdit.Create(mRename.FileName, mRename.Range, mRename.NewText)];
  end;
end;

function TMcpEditTools.ActionsAt(const AScope: TMcpRuleScope; const AFileName: string;
  ALine: Integer): TArray<TCodeAction>;
var
  mText: string;
  mAction: TCodeAction;
begin
  if not TryRead(AFileName, mText) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.IsNotReadable].Text, [AFileName]);
  end;
  Result := nil;
  for mAction in AScope.Checks.Actions(AFileName, TTextNames.RelativeTo(AScope.Root, AFileName), mText,
    AScope.Settings, TTextRange.Create(ALine - 1, 0, ALine - 1, MaxInt div 2)) do
  begin
    if (Length(mAction.Edits) > 0) and (mAction.Command = '') then
    begin
      Result := Result + [mAction];
    end;
  end;
end;

function TMcpEditTools.FixInputs(const AScope: TMcpRuleScope; const AFiles: TArray<string>; ADryRun: Boolean;
  out AUntouched: TArray<string>): TArray<TMcpFixInput>;
var
  mDirtyFiles: TArray<string>;
  mFileName, mText: string;
  mInput: TMcpFixInput;
begin
  // Ungespeicherte Dateien der IDE nicht anfassen; die übrigen laufen weiter.
  mDirtyFiles := nil;
  if not ADryRun then
  begin
    mDirtyFiles := UnsavedFiles;
  end;
  Result := nil;
  AUntouched := nil;
  for mFileName in AFiles do
  begin
    if MatchText(mFileName, mDirtyFiles) then
    begin
      AUntouched := AUntouched + [mFileName];
    end
    else if TryRead(mFileName, mText) then
    begin
      mInput.FileName := mFileName;
      mInput.RelativePath := TTextNames.RelativeTo(AScope.Root, mFileName);
      mInput.Text := mText;
      Result := Result + [mInput];
    end;
  end;
end;

/// <summary>Erschlossene Stellen, die rename_symbol nicht geändert hat; '' ohne.</summary>
function UnchangedReport(const AUnchanged: TArray<TReferenceLocation>): string;
var
  mLocation: TReferenceLocation;
begin
  Result := '';
  if Length(AUnchanged) = 0 then
  begin
    Exit;
  end;
  Result := sLineBreak + sLineBreak + cTexts[TEditToolsText.NotChangedPleaseCheckInferred].Fmt([Length(AUnchanged)]);
  for mLocation in AUnchanged do
  begin
    Result := Result + sLineBreak + Format('%s:%d:%d – %s: %s', [mLocation.FileName,
      mLocation.Range.StartPos.Line + 1, mLocation.Range.StartPos.Character + 1, mLocation.Confidence.ReasonName,
      mLocation.Confidence.Detail]);
  end;
end;

class function TMcpEditTools.Diff(const AFileName, AOld, ANew: string): string;
var
  mLine: string;
  mBuilder: TStringBuilder;
  mLabels: TTextDiffLabels;
begin
  mLabels.Line := cTexts[TEditToolsText.DiffLine].Text;
  mLabels.FromLine := cTexts[TEditToolsText.DiffFromLine].Text;
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendFormat('--- %s', [AFileName]).AppendLine;
    // Gleiche Zeilenzahl (z. B. Umbenennen): nur die geänderten Zeilen, sonst der geänderte Block.
    for mLine in TTextDiff.ChangedLines(TTextLines.SplitLines(AOld), TTextLines.SplitLines(ANew), mLabels) do
    begin
      mBuilder.AppendLine(mLine);
    end;
    Result := TrimRight(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Korrektur mit Titel oder Regelkennung ATitle; -1 ohne.</summary>
function ChosenAction(const AActions: TArray<TCodeAction>; const ATitle: string): Integer;
var
  mIndex: Integer;
begin
  // Über die Regelkennung nur echte Korrekturen: Unterdrücken behebt nichts und braucht seinen Titel (#1109).
  for mIndex := 0 to High(AActions) do
  begin
    if SameText(AActions[mIndex].Title, ATitle) or (SameText(AActions[mIndex].RuleId, ATitle) and
      not MatchStr(AActions[mIndex].Tag, [cRuleSuppressLineTag, cRuleSuppressFileTag])) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Liste der Korrekturen der Zeile; mit ATitle als Hinweis, dass es diese nicht gibt.</summary>
function ActionList(const AActions: TArray<TCodeAction>; const ATitle: string; ALine: Integer): string;
var
  mAction: TCodeAction;
begin
  if ATitle <> '' then
  begin
    Result := cTexts[TEditToolsText.NoFixInLineAvailable].Fmt([ATitle, ALine]);
  end
  else
  begin
    Result := cTexts[TEditToolsText.FixesInLineApplyWith].Fmt([ALine]);
  end;
  for mAction in AActions do
  begin
    Result := Result + sLineBreak + Format('- %s [%s]', [mAction.Title, mAction.RuleId]);
  end;
end;

function TMcpEditTools.Apply(const ATool: string; const AEdits: TArray<TMcpFileEdit>; ADryRun: Boolean): string;
var
  mChanges: TMcpFileChanges;
begin
  mChanges := Default(TMcpFileChanges);
  mChanges.Edits := AEdits;
  Result := ApplyChanges(ATool, mChanges, ADryRun);
end;

procedure TMcpEditTools.RefuseConflicts(const ANames: TArray<string>);
var
  mReason: string;
begin
  if TConflictGuard.BlocksAny(ANames, ReadText, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
end;

/// <summary>Bericht zum Plan: Kopfzeile, Diffs neuer, geänderter und gelöschter Dateien; AProtected (geschützte
/// Dateien, #2608) nur in der Vorschau.</summary>
function PlanReport(const APlan: TMcpChangePlan; ACount: Integer; ADryRun: Boolean; const AProtected: string): string;
var
  mIndex: Integer;
  mReport: TStringBuilder;
  mFiles: Integer;
begin
  mFiles := Length(APlan.Names) + Length(APlan.Created) + Length(APlan.Deleted);
  mReport := TStringBuilder.Create;
  try
    if ADryRun then
    begin
      mReport.AppendFormat(cTexts[TEditToolsText.PreviewDryRunChangesInFiles].Text, [ACount, mFiles]).AppendLine;
      if AProtected <> '' then
      begin
        mReport.AppendLine(AProtected);
      end;
    end
    else
    begin
      mReport.AppendFormat(cTexts[TEditToolsText.ChangesWrittenInFiles].Text, [ACount, mFiles]).AppendLine;
      if APlan.Held <> nil then
      begin
        mReport.AppendLine(cTexts[TEditToolsText.HeldInIde].Fmt([string.Join(', ', APlan.Held)]));
      end;
    end;
    for mIndex := 0 to High(APlan.Created) do
    begin
      mReport.AppendLine.AppendLine(TMcpEditTools.Diff(cTexts[TEditToolsText.NewFile].Fmt(
        [APlan.Created[mIndex].FileName]), '', APlan.Created[mIndex].Text));
    end;
    for mIndex := 0 to High(APlan.Names) do
    begin
      mReport.AppendLine.AppendLine(TMcpEditTools.Diff(APlan.Names[mIndex], APlan.OldTexts[mIndex],
        APlan.NewTexts[mIndex]));
    end;
    for mIndex := 0 to High(APlan.Deleted) do
    begin
      mReport.AppendLine.AppendLine(cTexts[TEditToolsText.DeletedFile].Fmt([APlan.Deleted[mIndex]]));
    end;
    for mIndex := 0 to High(APlan.NotDeleted) do
    begin
      mReport.AppendLine.AppendLine(cTexts[TEditToolsText.NotDeleted].Fmt([APlan.NotDeleted[mIndex]]));
    end;
    Result := TrimRight(mReport.ToString);
  finally
    mReport.Free;
  end;
end;

function TMcpEditTools.ApplyChanges(const ATool: string; const AChanges: TMcpFileChanges; ADryRun: Boolean): string;
var
  mPlan: TMcpChangePlan;
  mIndex: Integer;
  mGroups: TArray<TArray<TMcpFileEdit>>;
  mNewFiles, mUnchanged: TArray<string>;
  mProtected: string;
begin
  if AChanges.Count = 0 then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.NoChanges].Text);
  end;
  mPlan := Default(TMcpChangePlan);
  mNewFiles := nil;
  for mIndex := 0 to High(AChanges.Created) do
  begin
    mPlan.Created := mPlan.Created + [TMcpNewFile.Create(AChanges.Created[mIndex].FileName,
      NewFileText(AChanges.Created[mIndex], AChanges.Edits))];
    mNewFiles := mNewFiles + [AChanges.Created[mIndex].FileName];
  end;
  // Edits in gelöschten Dateien entfallen mit der Datei.
  mGroups := GroupByFile(EditsOutside(AChanges.Edits, mNewFiles + AChanges.Deleted), mPlan.Names);
  if not AChanges.RuleFix then
  begin
    RefuseConflicts(mPlan.Names + AChanges.Deleted);
  end;
  ReadAll(mPlan.Names, mGroups, mPlan.OldTexts, mPlan.NewTexts);
  mPlan.Deleted := AChanges.Deleted;
  SetLength(mGroups, Length(mPlan.Deleted));
  for mIndex := 0 to High(mGroups) do
  begin
    mGroups[mIndex] := nil;
  end;
  ReadAll(mPlan.Deleted, mGroups, mPlan.DeletedTexts, mUnchanged);
  mProtected := CheckProtected(mNewFiles + mPlan.Names + mPlan.Deleted, ADryRun);
  if not ADryRun then
  begin
    WritePlan(ATool, mPlan);
  end;
  Result := PlanReport(mPlan, AChanges.Count, ADryRun, mProtected);
  if not ADryRun then
  begin
    // Zurückgehaltene Dateien sind noch nicht geschrieben (#2605).
    WithoutHeld(mPlan.Held, mPlan.Names, mPlan.OldTexts, mPlan.NewTexts);
    Result := Result + FindingsAfterWrite(ATool, mPlan.Names, mPlan.OldTexts, mPlan.NewTexts);
  end;
end;

function TMcpEditTools.ConfirmInferred(const AUnchanged: TArray<TReferenceLocation>;
  const ANewName: string): Boolean;
var
  mText: string;
  mLocation: TReferenceLocation;
begin
  if (AUnchanged = nil) or not Assigned(FChoose) then
  begin
    Exit(False);
  end;
  mText := cTexts[TEditToolsText.AskInferred].Fmt([ANewName, Length(AUnchanged)]);
  for mLocation in AUnchanged do
  begin
    mText := mText + sLineBreak + Format('%s:%d – %s', [ExtractFileName(mLocation.FileName),
      mLocation.Range.StartPos.Line + 1, mLocation.Confidence.ReasonName]);
  end;
  Result := FChoose(mText, TArray<string>.Create(cTexts[TEditToolsText.AnswerRenameAll].Text,
    cTexts[TEditToolsText.AnswerRenameCertain].Text)) = 0;
end;

function TMcpEditTools.ConfirmFixes(AFileCount: Integer): Boolean;
var
  mChoice: Integer;
begin
  if (AFileCount < cConfirmFiles) or not Assigned(FChoose) then
  begin
    Exit(True);
  end;
  mChoice := FChoose(cTexts[TEditToolsText.AskFixes].Fmt([AFileCount]),
    TArray<string>.Create(cTexts[TEditToolsText.AnswerWrite].Text, cTexts[TEditToolsText.AnswerPreview].Text));
  // Ohne Weg zum Menschen wie bisher; abgelehnt oder ohne Antwort nur die Vorschau.
  Result := (mChoice = 0) or (mChoice = TMcpConfirm.cNotAsked);
end;

function TMcpEditTools.RenameSymbol(const AFileName: string; ALine, AColumn: Integer; const ANewName: string;
  ADryRun: Boolean): string;
var
  mEdits: TArray<TMcpFileEdit>;
  mUnchanged: TArray<TReferenceLocation>;
  mLocation: TReferenceLocation;
  mNote: string;
begin
  mEdits := RenameEdits(AFileName, ALine, AColumn, ANewName, mUnchanged);
  if Length(mEdits) = 0 then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.ThereIsNoSymbolThat].Text);
  end;
  mNote := '';
  if not ADryRun and ConfirmInferred(mUnchanged, ANewName) then
  begin
    for mLocation in mUnchanged do
    begin
      mEdits := mEdits + [TMcpFileEdit.Create(mLocation.FileName, mLocation.Range, ANewName)];
    end;
    mNote := sLineBreak + sLineBreak + cTexts[TEditToolsText.InferredRenamedToo].Fmt([Length(mUnchanged)]);
    mUnchanged := nil;
  end;
  Result := Apply('rename_symbol', mEdits, ADryRun) + mNote + UnchangedReport(mUnchanged);
end;

function TMcpEditTools.ApplyCodeAction(const AScope: TMcpRuleScope; const AFileName: string; ALine: Integer;
  const ATitle: string; ADryRun: Boolean): string;
var
  mActions: TArray<TCodeAction>;
  mChosen: Integer;
  mEdit: TTextEdit;
  mChanges: TMcpFileChanges;
begin
  mActions := ActionsAt(AScope, AFileName, ALine);
  if Length(mActions) = 0 then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.NoFixInLine].Text, [ALine]);
  end;
  mChosen := -1;
  if ATitle <> '' then
  begin
    mChosen := ChosenAction(mActions, ATitle);
    if mChosen < 0 then
    begin
      raise EMcpToolError.Create(ActionList(mActions, ATitle, ALine));
    end;
  end;
  if mChosen < 0 then
  begin
    Exit(ActionList(mActions, '', ALine));
  end;
  mChanges := Default(TMcpFileChanges);
  mChanges.RuleFix := True;
  for mEdit in mActions[mChosen].Edits do
  begin
    mChanges.Edits := mChanges.Edits + [TMcpFileEdit.Create(AFileName, mEdit.Range, mEdit.NewText)];
  end;
  Result := cTexts[TEditToolsText.FixHeading].Fmt([mActions[mChosen].Title]) + sLineBreak +
    ApplyChanges('apply_code_action', mChanges, ADryRun);
end;

/// <summary>Bericht von fix_findings: Zusammenfassung, nicht angefasste Dateien und Diff je geänderter Datei.
/// </summary>
function FixReport(const ARun: TMcpFixRun; const AUntouched: TArray<string>; ADryRun: Boolean): string;
var
  mReport: TStringBuilder;
  mFileName: string;
  mResult: TMcpFixOutput;
begin
  mReport := TStringBuilder.Create;
  try
    if ADryRun then
    begin
      mReport.AppendLine(ARun.PreviewSummary);
      mReport.AppendLine(cTexts[TEditToolsText.RepeatWithDryRunFalseTo].Text);
    end
    else
    begin
      mReport.AppendLine(ARun.WrittenSummary);
    end;
    for mFileName in AUntouched do
    begin
      mReport.AppendFormat(cTexts[TEditToolsText.NotTouchedUnsavedChangesIn].Text, [mFileName]).AppendLine;
    end;
    // Andere Dateien (.dproj zur .dpr) haben keinen eigenen Diff: Er steht bei der Datei, zu der sie gehören.
    for mResult in ARun.Files do
    begin
      if mResult.Changed and (mResult.Diff <> '') then
      begin
        mReport.AppendLine.Append(mResult.Diff);
      end;
    end;
    Result := TrimRight(mReport.ToString);
  finally
    mReport.Free;
  end;
end;

/// <summary>Namen sowie alte und neue Texte der Dateien, die fix_findings geändert hat.</summary>
procedure ChangedTexts(const AResults: TArray<TMcpFixOutput>; out ANames, AOldTexts, ANewTexts: TArray<string>);
var
  mResult: TMcpFixOutput;
begin
  ANames := nil;
  AOldTexts := nil;
  ANewTexts := nil;
  for mResult in AResults do
  begin
    if mResult.Changed then
    begin
      ANames := ANames + [mResult.FileName];
      AOldTexts := AOldTexts + [mResult.OldText];
      ANewTexts := ANewTexts + [mResult.NewText];
    end;
  end;
end;

function TMcpEditTools.FixFindings(const AScope: TMcpRuleScope; const AFiles, AFixRules: TArray<string>;
  const AMinConfidence: string; ADryRun: Boolean): string;
var
  mError: string;
  mUntouched: TArray<string>;
  mInputs: TArray<TMcpFixInput>;
  mRun: TMcpFixRun;
  mProtected, mNote: string;
  mNames, mOldTexts, mNewTexts: TArray<string>;
  mDryRun: Boolean;
begin
  if AFixRules = nil then
  begin
    raise EMcpToolError.Create(cTexts[TEditToolsText.ArgumentRulesMissingRuleIds].Text);
  end;
  mInputs := FixInputs(AScope, AFiles, ADryRun, mUntouched);
  if not FBulkFix.Run(mInputs, AFixRules, AMinConfidence, AScope.Settings, mRun, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
  ChangedTexts(mRun.Files, mNames, mOldTexts, mNewTexts);
  mDryRun := ADryRun;
  mNote := '';
  if not mDryRun and not ConfirmFixes(Length(mNames)) then
  begin
    mDryRun := True;
    mNote := sLineBreak + sLineBreak + cTexts[TEditToolsText.FixesNotWritten].Text;
  end;
  mProtected := CheckProtected(mNames, mDryRun);
  if not mDryRun then
  begin
    WriteFixes(AFixRules, mRun.Files);
  end;
  Result := FixReport(mRun, mUntouched, mDryRun) + mNote;
  if not mDryRun and (mNames <> nil) then
  begin
    Result := Result + FindingsAfterWrite('fix_findings', mNames, mOldTexts, mNewTexts);
  end;
  if mProtected <> '' then
  begin
    Result := Result + sLineBreak + sLineBreak + mProtected;
  end;
end;

/// <summary>Ergebnis von format_code ohne Syntaxfehler: Zahl und erste Abweichungen; '' ohne Abweichung.</summary>
function DeviationReport(const AFileName: string; const AOutcome: TMcpFormatOutcome): string;
const
  cShown = 20;
var
  mLines: TArray<string>;
  mShown: Integer;
  mIndex: Integer;
begin
  mShown := Length(AOutcome.Deviations);
  if mShown > cShown then
  begin
    mShown := cShown;
  end;
  SetLength(mLines, mShown + 1);
  mLines[0] := cTexts[TEditToolsText.DeviationsFromTheFormatRules].Fmt([ExtractFileName(AFileName),
    Length(AOutcome.Deviations)]);
  for mIndex := 0 to mShown - 1 do
  begin
    mLines[mIndex + 1] := cTexts[TEditToolsText.Line].Fmt([AOutcome.Deviations[mIndex].Line + 1,
      AOutcome.Deviations[mIndex].Message]);
  end;
  if Length(AOutcome.Deviations) > cShown then
  begin
    mLines := mLines + [cTexts[TEditToolsText.AndMore].Fmt([Length(AOutcome.Deviations) - cShown])];
  end;
  if not AOutcome.Stable then
  begin
    mLines := mLines + [cTexts[TEditToolsText.NoteTheFormattingIsNot].Text];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

/// <summary>Formatiert AText; EMcpToolError bei Syntaxfehlern und Merge-Konflikten (die Marken bekämen eine
/// Einrückung).</summary>
function FormatOrFail(const AFormatting: IMcpFormatting; const AStyle: TFormatStyle; const AFileName,
  AText: string; const ALines: TMcpFormatLines; const ASource: TPascalSource): TMcpFormatOutcome;
var
  mReason: string;
begin
  if TConflictGuard.Blocks(AText, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  Result := AFormatting.Format(AText, AStyle, ALines, ASource);
  if Result.HasSyntaxError then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.SyntaxErrorInLineNot].Text,
      [ExtractFileName(AFileName), Result.SyntaxErrorLine + 1, Result.SyntaxErrorMessage]);
  end;
end;

function TMcpEditTools.FormatCode(const AStyle: TFormatStyle; const AFileName, AText: string;
  const ALines: TMcpFormatLines): string;
var
  mOutcome: TMcpFormatOutcome;
begin
  mOutcome := FormatOrFail(FFormatting, AStyle, AFileName, AText, ALines,
    TPascalPreprocessor.SourceFor(FCheckSource, AFileName));
  if not mOutcome.Changed then
  begin
    Exit(cTexts[TEditToolsText.NoDeviationFromTheFormat].Text);
  end;
  Result := DeviationReport(AFileName, mOutcome) + sLineBreak + sLineBreak +
    cTexts[TEditToolsText.FormattedTextPascal].Fmt([mOutcome.Formatted]);
end;

function TMcpEditTools.FormatCode(const AStyle: TFormatStyle; const AFileName: string;
  const ALines: TMcpFormatLines; ADryRun: Boolean): string;
var
  mText: string;
  mOutcome: TMcpFormatOutcome;
  mEdit: TTextEdit;
  mEdits: TArray<TMcpFileEdit>;
begin
  if not TryRead(AFileName, mText) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TEditToolsText.IsNotReadable].Text, [AFileName]);
  end;
  mOutcome := FormatOrFail(FFormatting, AStyle, AFileName, mText, ALines,
    TPascalPreprocessor.SourceFor(FCheckSource, AFileName));
  if not mOutcome.Changed then
  begin
    Exit(cTexts[TEditToolsText.NoDeviationFromTheFormat2].Fmt([ExtractFileName(AFileName)]));
  end;
  mEdits := nil;
  for mEdit in TTextChanges.Diff(mText, mOutcome.Formatted) do
  begin
    mEdits := mEdits + [TMcpFileEdit.Create(AFileName, mEdit.Range, mEdit.NewText)];
  end;
  // Die Datei behält ihre Zeilenenden (TFileEncoding beim Schreiben); andere setzt --format-write um.
  if Length(mEdits) = 0 then
  begin
    Exit(DeviationReport(AFileName, mOutcome) + sLineBreak + cTexts[TEditToolsText.OnlyTheLineEndingsDiffer].Text);
  end;
  Result := DeviationReport(AFileName, mOutcome) + sLineBreak + sLineBreak + Apply('format_code', mEdits, ADryRun);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.EditTools', cTexts);

end.
