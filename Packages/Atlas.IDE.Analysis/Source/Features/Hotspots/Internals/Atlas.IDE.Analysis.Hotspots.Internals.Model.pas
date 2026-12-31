/// <summary>Antworten und Befehle des Fensters „Atlas-Hotspots“ (#1354), ohne VCL und Open Tools API.</summary>
/// <remarks>
/// - TAtlasHotspotAnswer.Parse liest die Antwort von atlas.hotspots (Format 1
///   aus THotspotReport.Json des Servers) samt „keine Versionsverwaltung“ und
///   „ausgeschaltet“; Pfade werden mit "root" zu vollständigen Pfaden.
/// - TAtlasHotspotCommands baut die Argumente von atlas.hotspots und
///   atlas.hotspots.saveReport.
/// Die Daten stehen in Atlas.IDE.Analysis.Hotspots.Contract, das Blasendiagramm in
/// Atlas.IDE.Analysis.Hotspots.Hosting.ChartLayout.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Internals.Model;

interface

uses
  Atlas.IDE.Analysis.Hotspots.Contract;

type
  TAtlasHotspotAnswer = record
    /// <summary>Antwort lesen. AEnabled = hotspots.enabled; AHasVcs False mit AMessage (Grund), wenn keine
    /// Versionsverwaltung greift. False bei unlesbarer Antwort.</summary>
    class function Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled, AHasVcs: Boolean;
      out AMessage: string): Boolean; static;
  end;

  TAtlasHotspotCommands = class
  public const
    cCommand = cAtlasHotspotsCommand;
    cSaveCommand = cAtlasHotspotsSaveCommand;
  public
    /// <summary>[uri, {"level", "format": "json", "refresh"}] für atlas.hotspots; ARefresh rechnet neu, auch wenn
    /// der Server ein Ergebnis zum Stand hat („Neu berechnen“).</summary>
    class function Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string; static;
    /// <summary>[uri, Datei, {"level"}] für atlas.hotspots.saveReport.</summary>
    class function SaveArguments(const AProjectUri, AFileName, ALevel: string): string; static;
    /// <summary>Geschriebene Datei aus der Antwort von saveReport; '' bei Fehler oder solange gerechnet wird.
    /// </summary>
    class function SavedFile(const AAnswer: string): string; static;
    /// <summary>Antwort "pending": Der Server rechnet noch.</summary>
    class function IsPending(const AAnswer: string): Boolean; static;
    /// <summary>Spalte (ab 0) des Namens AName (TFoo.Bar bzw. Unit) in der Zeile ALineText: der letzte Teil als
    /// ganzes Wort, ohne Groß-/Kleinschreibung; -1, wenn er fehlt. Für „Auswirkungen anzeigen“.</summary>
    class function NameColumn(const ALineText, AName: string): Integer; static;
    /// <summary>Lage (Zeile und Spalte ab 0) des Symbols einer Tabellenzeile in ALines: der Name AMethod in der Zeile
    /// ALine; ohne AMethod der letzte Teil des Unit-Namens in der unit-Zeile. False, wenn er fehlt.</summary>
    class function SymbolPlace(const ALines: TArray<string>; ALine: Integer; const AMethod: string;
      out AFoundLine, AColumn: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Plugin.Editor.CommentLexer;

function FullPath(const ARoot, APath: string): string;
begin
  if ARoot = '' then
  begin
    Exit(APath);
  end;
  Result := IncludeTrailingPathDelimiter(ARoot) + StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

function ReadCommit(const AValue: TJSONValue): TAtlasHotspotCommit;
var
  mCommit: TJSONObject;
begin
  Result := Default(TAtlasHotspotCommit);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mCommit := TJSONObject(AValue);
  Result.Revision := TJsonRead.Text(mCommit, 'revision');
  Result.Author := TJsonRead.Text(mCommit, 'author');
  Result.Date := TJsonRead.Text(mCommit, 'date');
  Result.Summary := TJsonRead.Text(mCommit, 'summary');
  Result.Added := TJsonRead.IntOr(mCommit, 'added', -1);
  Result.Deleted := TJsonRead.IntOr(mCommit, 'deleted', -1);
end;

function ReadHistory(const AArray: TJSONArray): TArray<TAtlasHotspotCommit>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AArray = nil then
  begin
    Exit;
  end;
  SetLength(Result, AArray.Count);
  for mIndex := 0 to AArray.Count - 1 do
  begin
    Result[mIndex] := ReadCommit(AArray.Items[mIndex]);
  end;
end;

function ReadEntry(const AValue: TJSONValue; const ARoot: string): TAtlasHotspotEntry;
var
  mItem: TJSONObject;
begin
  Result := Default(TAtlasHotspotEntry);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mItem := TJSONObject(AValue);
  Result.UnitName := TJsonRead.Text(mItem, 'unit');
  Result.Path := TJsonRead.Text(mItem, 'path');
  Result.FileName := FullPath(ARoot, Result.Path);
  Result.Method := TJsonRead.Text(mItem, 'method');
  Result.Line := TJsonRead.IntOr(mItem, 'line', 1);
  Result.EndLine := TJsonRead.IntOr(mItem, 'endLine', Result.Line);
  Result.Changes := TJsonRead.IntOr(mItem, 'changes', 0);
  Result.Authors := TJsonRead.IntOr(mItem, 'authors', 0);
  Result.AuthorNames := TJsonRead.Strings(mItem, 'authorNames');
  Result.Added := TJsonRead.IntOr(mItem, 'added', -1);
  Result.Deleted := TJsonRead.IntOr(mItem, 'deleted', -1);
  Result.LastChange := TJsonRead.Text(mItem, 'lastChange');
  Result.Complexity := TJsonRead.IntOr(mItem, 'complexity', 0);
  Result.Lines := TJsonRead.IntOr(mItem, 'lines', 0);
  Result.PastComplexity := TJsonRead.IntOr(mItem, 'pastComplexity', -1);
  Result.Trend := TJsonRead.Text(mItem, 'trend');
  Result.Score := TJsonRead.Float(mItem, 'score');
  Result.History := ReadHistory(TJsonRead.Items(mItem, 'history'));
end;

function ReadEntries(const AArray: TJSONArray; const ARoot: string): TArray<TAtlasHotspotEntry>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AArray = nil then
  begin
    Exit;
  end;
  SetLength(Result, AArray.Count);
  for mIndex := 0 to AArray.Count - 1 do
  begin
    Result[mIndex] := ReadEntry(AArray.Items[mIndex], ARoot);
  end;
end;
{ TAtlasHotspotModel }

function ReadPair(const AValue: TJSONValue; const ARoot: string): TAtlasHotspotPair;
var
  mItem, mFirst, mSecond: TJSONObject;
begin
  Result := Default(TAtlasHotspotPair);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mItem := TJSONObject(AValue);
  mFirst := TJsonRead.Obj(mItem, 'first');
  mSecond := TJsonRead.Obj(mItem, 'second');
  Result.FirstUnit := TJsonRead.Text(mFirst, 'unit');
  Result.FirstPath := TJsonRead.Text(mFirst, 'path');
  Result.FirstFile := FullPath(ARoot, Result.FirstPath);
  Result.SecondUnit := TJsonRead.Text(mSecond, 'unit');
  Result.SecondPath := TJsonRead.Text(mSecond, 'path');
  Result.SecondFile := FullPath(ARoot, Result.SecondPath);
  Result.Shared := TJsonRead.IntOr(mItem, 'shared', 0);
  Result.FirstChanges := TJsonRead.IntOr(mItem, 'firstChanges', 0);
  Result.SecondChanges := TJsonRead.IntOr(mItem, 'secondChanges', 0);
  Result.Ratio := TJsonRead.Float(mItem, 'ratio');
end;

function ReadCoupling(const AArray: TJSONArray; const ARoot: string): TArray<TAtlasHotspotPair>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AArray = nil then
  begin
    Exit;
  end;
  SetLength(Result, AArray.Count);
  for mIndex := 0 to AArray.Count - 1 do
  begin
    Result[mIndex] := ReadPair(AArray.Items[mIndex], ARoot);
  end;
end;

/// <summary>Daten der Auswertung; False ohne Daten oder bei einem anderen Format.</summary>
function ReadData(const AData: TJSONObject; var AModel: TAtlasHotspotModel): Boolean;
begin
  Result := (AData <> nil) and (TJsonRead.IntOr(AData, 'format', 0) = TAtlasHotspotModel.cFormat);
  if not Result then
  begin
    Exit;
  end;
  AModel.Title := TJsonRead.Text(AData, 'title');
  AModel.Vcs := TJsonRead.Text(AData, 'vcs');
  AModel.Head := TJsonRead.Text(AData, 'head');
  AModel.Months := TJsonRead.IntOr(AData, 'months', 0);
  AModel.Since := TJsonRead.Text(AData, 'since');
  AModel.Commits := TJsonRead.IntOr(AData, 'commits', 0);
  AModel.Level := TJsonRead.Text(AData, 'level');
  AModel.Units := ReadEntries(TJsonRead.Items(AData, 'units'), AModel.Root);
  AModel.Methods := ReadEntries(TJsonRead.Items(AData, 'methods'), AModel.Root);
  AModel.Coupling := ReadCoupling(TJsonRead.Items(AData, 'coupling'), AModel.Root);
end;

function ReadAnswer(const AAnswer: TJSONObject; var AModel: TAtlasHotspotModel; var AEnabled, AHasVcs: Boolean;
  var AMessage: string): Boolean;
begin
  if not (AAnswer.GetValue('enabled') is TJSONBool) then
  begin
    Exit(False);
  end;
  AEnabled := TJsonRead.Flag(AAnswer, 'enabled');
  if not AEnabled then
  begin
    Exit(True);
  end;
  AHasVcs := TJsonRead.Flag(AAnswer, 'vcs');
  if not AHasVcs then
  begin
    AMessage := TJsonRead.Text(AAnswer, 'message');
    Exit(AAnswer.GetValue('vcs') is TJSONBool);
  end;
  AModel.Root := TJsonRead.Text(AAnswer, 'root');
  AModel.Pending := TJsonRead.Flag(AAnswer, 'pending');
  Result := AModel.Pending or ReadData(TJsonRead.Obj(AAnswer, 'data'), AModel);
end;
{ TAtlasHotspotAnswer }

class function TAtlasHotspotAnswer.Parse(const AAnswer: string; out AModel: TAtlasHotspotModel;
  out AEnabled, AHasVcs: Boolean; out AMessage: string): Boolean;
var
  mRoot: TJSONValue;
begin
  AModel := Default(TAtlasHotspotModel);
  AEnabled := False;
  AHasVcs := False;
  AMessage := '';
  mRoot := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := (mRoot is TJSONObject) and ReadAnswer(TJSONObject(mRoot), AModel, AEnabled, AHasVcs, AMessage);
  finally
    mRoot.Free;
  end;
end;
{ TAtlasHotspotCommands }

class function TAtlasHotspotCommands.Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string;
var
  mItems: TJSONArray;
  mOption: TJSONObject;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AProjectUri);
    mOption := TJSONObject.Create;
    mOption.AddPair('level', ALevel);
    mOption.AddPair('format', 'json');
    if ARefresh then
    begin
      mOption.AddPair('refresh', TJSONBool.Create(True));
    end;
    mItems.AddElement(mOption);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasHotspotCommands.SaveArguments(const AProjectUri, AFileName, ALevel: string): string;
var
  mItems: TJSONArray;
  mOption: TJSONObject;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AProjectUri);
    mItems.Add(AFileName);
    mOption := TJSONObject.Create;
    mOption.AddPair('level', ALevel);
    mItems.AddElement(mOption);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasHotspotCommands.SavedFile(const AAnswer: string): string;
var
  mRoot: TJSONValue;
begin
  Result := '';
  mRoot := TJSONObject.ParseJSONValue(AAnswer);
  try
    if mRoot is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mRoot), 'file');
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasHotspotCommands.IsPending(const AAnswer: string): Boolean;
var
  mRoot: TJSONValue;
begin
  mRoot := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := (mRoot is TJSONObject) and TJsonRead.Flag(TJSONObject(mRoot), 'pending');
  finally
    mRoot.Free;
  end;
end;

function IsNameChar(AChar: Char): Boolean;
const
  // Zeichen jenseits von ASCII (Umlaute usw.) zählen wie Buchstaben.
  cLastAscii = 127;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (Ord(AChar) > cLastAscii);
end;

/// <summary>True, wenn AWord (klein) den Kopf einer Quelldatei beginnt.</summary>
function IsHeadWord(const AWord: string): Boolean;
begin
  Result := (AWord = 'unit') or (AWord = 'program') or (AWord = 'library') or (AWord = 'package');
end;

/// <summary>Lage des letzten Teils des Unit-Namens in ATokens, das mit dem Kopf beginnt.</summary>
function LastNamePart(const ATokens: TArray<TAtlasCodeToken>; out ALine, AColumn: Integer): Boolean;
var
  mIndex: Integer;
begin
  ALine := -1;
  AColumn := -1;
  mIndex := 1;
  while (mIndex <= High(ATokens)) and ATokens[mIndex].IsWord do
  begin
    ALine := ATokens[mIndex].StartPos.Line;
    AColumn := ATokens[mIndex].StartPos.Character;
    // Ein Wort ohne Punkt davor ist eine Direktive (platform, deprecated).
    if (mIndex = High(ATokens)) or (ATokens[mIndex + 1].Text <> '.') then
    begin
      Break;
    end;
    Inc(mIndex, 2);
  end;
  Result := ALine >= 0;
end;

/// <summary>True, wenn in ALine ein Wort steht, mit dem der Kopf einer Datei beginnt, auch hinter Kommentar.</summary>
function MayHoldHead(const ALine: string): Boolean;
var
  mWord: string;
begin
  for mWord in ALine.ToLower.Split([' ', #9, '}', ')']) do
  begin
    if IsHeadWord(mWord) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Lage des Unit-Namens in ALines; False ohne Kopf.</summary>
function UnitNamePlace(const ALines: TArray<string>; out ALine, AColumn: Integer): Boolean;
var
  mIndex: Integer;
  mTokens: TArray<TAtlasCodeToken>;
begin
  ALine := -1;
  AColumn := -1;
  Result := False;
  for mIndex := 0 to High(ALines) do
  begin
    if not MayHoldHead(ALines[mIndex]) then
    begin
      Continue;
    end;
    // Nur bis zu dieser Zeile lesen: Ob sie in einem Kommentar steht, entscheidet der Text davor.
    mTokens := TAtlasCommentLexer.Tokens(Copy(ALines, 0, mIndex + 1));
    if Length(mTokens) > 0 then
    begin
      Exit(IsHeadWord(mTokens[0].Text) and LastNamePart(mTokens, ALine, AColumn));
    end;
  end;
end;

class function TAtlasHotspotCommands.SymbolPlace(const ALines: TArray<string>; ALine: Integer;
  const AMethod: string; out AFoundLine, AColumn: Integer): Boolean;
begin
  if AMethod = '' then
  begin
    Exit(UnitNamePlace(ALines, AFoundLine, AColumn));
  end;
  AFoundLine := ALine;
  AColumn := -1;
  if (ALine >= 0) and (ALine <= High(ALines)) then
  begin
    AColumn := NameColumn(ALines[ALine], AMethod);
  end;
  Result := AColumn >= 0;
end;

class function TAtlasHotspotCommands.NameColumn(const ALineText, AName: string): Integer;
var
  mName, mLine: string;
  mDot, mFrom, mFound: Integer;
begin
  Result := -1;
  mName := Trim(AName);
  mDot := mName.LastIndexOf('.');
  if mDot >= 0 then
  begin
    mName := mName.Substring(mDot + 1);
  end;
  if mName = '' then
  begin
    Exit;
  end;
  mLine := LowerCase(ALineText);
  mName := LowerCase(mName);
  mFrom := 0;
  while True do
  begin
    mFound := mLine.IndexOf(mName, mFrom);
    if mFound < 0 then
    begin
      Exit;
    end;
    if ((mFound = 0) or not IsNameChar(mLine.Chars[mFound - 1])) and
      ((mFound + Length(mName) >= Length(mLine)) or not IsNameChar(mLine.Chars[mFound + Length(mName)])) then
    begin
      Exit(mFound);
    end;
    mFrom := mFound + 1;
  end;
end;
end.
