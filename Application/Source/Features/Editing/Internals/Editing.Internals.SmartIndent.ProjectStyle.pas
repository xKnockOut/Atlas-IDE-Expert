/// <summary>Stil des Projekts hinter then, else und do, wenn die Datei selbst keinen zeigt; je Projekt
/// zwischengespeichert.</summary>
/// <remarks>
/// Stil des Projekts hinter then, else und do (#3317): Hat die Datei selbst
/// keine Zeile hinter then/else/do am Zeilenende, zählt Editing.Internals.SmartIndent die
/// übrigen Units des Projekts. Gezählt wird wie in der Datei (begin auf der
/// Spalte der Anweisung gegen eingerückte Zeilen), über höchstens cMaxFiles
/// Units und nur bis cEnoughExamples Beispiele. Das Ergebnis bleibt je Projekt
/// gemerkt, bis sich die Zahl der Projektdateien ändert oder cRecheckMs
/// vergangen sind.</remarks>
unit Editing.Internals.SmartIndent.ProjectStyle;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Editing.Internals.SmartIndent;

type
  /// <summary>Gemerkter Stil je Projekt; die Rechnung selbst in StyleOf.</summary>
  TSmartIndentProjectStyles = class
  public const
    /// <summary>Höchstens so viele Units werden gelesen.</summary>
    cMaxFiles = 100;
    /// <summary>Ab so vielen Beispielen steht der Stil fest.</summary>
    cEnoughExamples = 300;
    /// <summary>Nach dieser Zeit wird neu gezählt (Millisekunden).</summary>
    cRecheckMs = 10 * 60 * 1000;
  private type
    TEntry = record
      Style: TThenDoIndent;
      FileCount: Integer;
      CountedAt: UInt64;
    end;
  private
    FLock: TObject;
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Gemerkter Stil zu AKey, solange die Dateizahl AFileCount gleich und der Eintrag jung genug ist; False
    /// sonst (AStyle dann Indent).</summary>
    function TryCached(const AKey: string; AFileCount: Integer; out AStyle: TThenDoIndent): Boolean;
  public
    /// <summary>Leerer Speicher; Zugriffe laufen unter einer eigenen Sperre.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Keep, wenn in den Units unter AFiles (.pas, .dpr, .dpk) begin auf der Spalte der Anweisung überwiegt;
    /// sonst, auch ohne Beispiele, Indent.</summary>
    class function StyleOf(const AFiles: TArray<string>; AIndentSize: Integer;
      const ARead: TDocumentReadText): TThenDoIndent; static;
    /// <summary>StyleOf für das Projekt AKey, gemerkt.</summary>
    function StyleFor(const AKey: string; const AFiles: TArray<string>; AIndentSize: Integer;
      const ARead: TDocumentReadText): TThenDoIndent;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.Names;

{ TSmartIndentProjectStyles }

constructor TSmartIndentProjectStyles.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FEntries := TDictionary<string, TEntry>.Create(8);
end;

destructor TSmartIndentProjectStyles.Destroy;
begin
  FEntries.Free;
  FLock.Free;
  inherited;
end;

class function TSmartIndentProjectStyles.StyleOf(const AFiles: TArray<string>; AIndentSize: Integer;
  const ARead: TDocumentReadText): TThenDoIndent;
var
  mFileName, mText: string;
  mCount, mTotal: TThenDoCount;
  mRead: Integer;
begin
  mTotal := Default(TThenDoCount);
  mRead := 0;
  for mFileName in AFiles do
  begin
    if (mRead >= cMaxFiles) or (mTotal.Aligned + mTotal.Indented >= cEnoughExamples) then
    begin
      Break;
    end;
    if TTextNames.IsPascalFile(mFileName) and ARead(mFileName, mText) then
    begin
      Inc(mRead);
      mCount := TSmartIndent.ThenDoCount(mText, AIndentSize);
      Inc(mTotal.Aligned, mCount.Aligned);
      Inc(mTotal.Indented, mCount.Indented);
    end;
  end;
  Result := TThenDoIndent.Indent;
  if mTotal.Aligned > mTotal.Indented then
  begin
    Result := TThenDoIndent.Keep;
  end;
end;

function TSmartIndentProjectStyles.TryCached(const AKey: string; AFileCount: Integer;
  out AStyle: TThenDoIndent): Boolean;
var
  mEntry: TEntry;
begin
  AStyle := TThenDoIndent.Indent;
  System.TMonitor.Enter(FLock);
  try
    Result := FEntries.TryGetValue(AKey, mEntry) and (mEntry.FileCount = AFileCount) and
      (TThread.GetTickCount64 - mEntry.CountedAt < cRecheckMs);
    if Result then
    begin
      AStyle := mEntry.Style;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TSmartIndentProjectStyles.StyleFor(const AKey: string; const AFiles: TArray<string>; AIndentSize: Integer;
  const ARead: TDocumentReadText): TThenDoIndent;
var
  mEntry: TEntry;
  mKey: string;
begin
  // Pfade unter Windows ohne Groß-/Kleinschreibung.
  mKey := AnsiUpperCase(AKey);
  if TryCached(mKey, Length(AFiles), Result) then
  begin
    Exit;
  end;
  // Außerhalb der Sperre zählen; zählen zwei Anfragen gleichzeitig, gilt die letzte.
  Result := StyleOf(AFiles, AIndentSize, ARead);
  mEntry.Style := Result;
  mEntry.FileCount := Length(AFiles);
  mEntry.CountedAt := TThread.GetTickCount64;
  System.TMonitor.Enter(FLock);
  try
    FEntries.AddOrSetValue(mKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
