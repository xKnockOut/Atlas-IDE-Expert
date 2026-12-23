/// <summary>Strukturvergleich ohne VCL: Antwort des Servers lesen, Zeilen und Texte der Liste, Zeilenunterschied des
/// gewählten Elements.</summary>
/// <remarks>
/// Fenster „Atlas-Strukturvergleich“ (#3954) ohne VCL: Argumente und Antwort von atlas.server.compareUnits, die Zeilen
/// der Liste und ihre Texte, darunter die Einzelheiten.
/// - Einzelheiten eines Elements: nur seine Zeilen, entfallene mit „-“, neue mit „+“; lange gleiche Strecken stehen
///   als Zahl. Bei einem überall ersetzten Bezeichner stehen dort die Stellen mit Zeilennummer.
/// - WholeDiff ist der gewohnte Zeilenvergleich der ganzen Datei, wenn sich nicht nach Struktur vergleichen lässt.
/// Die Unit liegt in der Rolle Hosting: Frame und Dienst nutzen sie, Hosting darf kein Root importieren.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Hosting.View;

interface

uses
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  /// <summary>Zeilen, Texte und Argumente des Strukturvergleichs.</summary>
  TAtlasStructureCompareView = class
  public const
    /// <summary>Serverbefehl für den Vergleich.</summary>
    cCommand = 'atlas.server.compareUnits';
    /// <summary>So viele gleiche Zeilen stehen um eine Änderung herum.</summary>
    cContext = 3;
  public
    /// <summary>Argumente des Befehls als JSON-Text; AUnits: andere Units derselben Änderung.</summary>
    class function Arguments(const AVersions: TAtlasStructureVersions;
      const AUnits: TArray<TAtlasStructureUnit>): string; static;
    /// <summary>Liest die Antwort; False bei unlesbarer Antwort oder Fehler.</summary>
    class function Parse(const AText: string; out AAnswer: TAtlasStructureAnswer): Boolean; static;
    /// <summary>Lassen sich beide Stände nach Struktur vergleichen (Delphi-Quelltext)?</summary>
    class function CanCompare(const AVersions: TAtlasStructureVersions): Boolean; static;
    /// <summary>Änderungen, in deren Namen oder Text ASearch vorkommt ('' = alle).</summary>
    class function Matching(const AChanges: TAtlasStructureChanges; const ASearch: string): TAtlasStructureChanges;
      static;
    /// <summary>Zeichen, Element und Änderung der Zeile AChange.</summary>
    class function Cells(const AChange: TAtlasStructureChange): TArray<string>; static;
    /// <summary>Schlüssel der Zeile: Art und Name.</summary>
    class function Key(const AChange: TAtlasStructureChange): string; static;
    /// <summary>Statuszeile: Zahl der Änderungen und der ausgeblendeten unveränderten Elemente.</summary>
    class function Summary(const AAnswer: TAtlasStructureAnswer): string; static;
    /// <summary>Überschrift: Datei und beide Stände.</summary>
    class function Heading(const AVersions: TAtlasStructureVersions): string; static;
    /// <summary>Stelle, die ein Doppelklick auf AChange zeigt: das Element im neuen Stand oder in seiner neuen Unit
    /// bzw. die erste Stelle des Bezeichners; False, wenn es keine gibt.</summary>
    class function TryPlace(const AVersions: TAtlasStructureVersions; const AChange: TAtlasStructureChange;
      out APlace: TAtlasStructurePlace): Boolean; static;
    /// <summary>Einzelheiten zu AChange: Zeilenunterschied nur dieses Elements bzw. die Stellen des Bezeichners.
    /// </summary>
    class function Details(const AVersions: TAtlasStructureVersions; const AChange: TAtlasStructureChange): string;
      static;
    /// <summary>Zeilenvergleich der ganzen Datei.</summary>
    class function WholeDiff(const AVersions: TAtlasStructureVersions): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Chars,
  Atlas.Text.Diff,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts;

const
  /// <summary>Namen der Änderungsarten in der Antwort des Servers.</summary>
  cKinds: array[TAtlasStructureChangeKind] of string = ('changed', 'added', 'removed', 'moved', 'movedToUnit',
    'renamed', 'identifierRenamed');
  /// <summary>Zeichen vor dem Namen.</summary>
  cMarks: array[TAtlasStructureChangeKind] of string = ('~', '+', '−', '↕', '→', '✎', '✎');
  /// <summary>Alter und neuer Stand: Texte in den Argumenten, Zeilen in der Antwort.</summary>
  cOld = 'old';
  cNew = 'new';
  cArrow = ' → ';
  cDot = ' · ';
  cEqualMark = '  ';
  cOldMark = '- ';
  cNewMark = '+ ';
  /// <summary>Höchstens so viele Stellen eines Bezeichners stehen in den Einzelheiten.</summary>
  cMaxPlaces = 200;

type
  /// <summary>Sammelt den Zeilenunterschied zweier Ausschnitte und fasst lange gleiche Strecken zusammen.</summary>
  TDiffWriter = class
  private
    FLines: TList<string>;
    FNew: TArray<string>;
    /// <summary>AFrom bis vor ATo aus dem neuen Ausschnitt als gleiche Zeilen.</summary>
    procedure AddEqualLines(AFrom, ATo: Integer);
  public
    constructor Create(const ANew: TArray<string>);
    destructor Destroy; override;
    /// <summary>Gleiche Strecke AFrom bis vor ATo; am Anfang bzw. Ende des Ausschnitts nur mit einer Seite
    /// Umgebung.</summary>
    procedure Equal(AFrom, ATo: Integer);
    /// <summary>ACount Zeilen aus ALines ab AFrom mit AMark davor.</summary>
    procedure Changed(const AMark: string; const ALines: TArray<string>; AFrom, ACount: Integer);
    /// <summary>Zeilen von oben nach unten.</summary>
    function ToArray: TArray<string>;
  end;

function UiText(AId: TAtlasStructureTextId): string;
begin
  Result := TAtlasStructureTexts.Text(AId);
end;

{ TDiffWriter }

constructor TDiffWriter.Create(const ANew: TArray<string>);
begin
  inherited Create;
  FNew := ANew;
  FLines := TList<string>.Create;
end;

destructor TDiffWriter.Destroy;
begin
  FLines.Free;
  inherited;
end;

procedure TDiffWriter.AddEqualLines(AFrom, ATo: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFrom to ATo - 1 do
  begin
    FLines.Add(cEqualMark + FNew[mIndex]);
  end;
end;

procedure TDiffWriter.Equal(AFrom, ATo: Integer);
var
  mHead: Integer;
  mTail: Integer;
begin
  // Hinter der letzten Änderung und vor der nächsten; am Rand des Elements entfällt die äußere Seite.
  mHead := AFrom + TAtlasStructureCompareView.cContext;
  if AFrom = 0 then
  begin
    mHead := AFrom;
  end;
  mTail := ATo - TAtlasStructureCompareView.cContext;
  if ATo = Length(FNew) then
  begin
    mTail := ATo;
  end;
  // Eine einzelne Zeile lohnt keine Zusammenfassung.
  if mTail - mHead <= 1 then
  begin
    AddEqualLines(AFrom, ATo);
    Exit;
  end;
  AddEqualLines(AFrom, mHead);
  FLines.Add(TAtlasStructureTexts.Fmt(TAtlasStructureTextId.Skipped, [mTail - mHead]));
  AddEqualLines(mTail, ATo);
end;

procedure TDiffWriter.Changed(const AMark: string; const ALines: TArray<string>; AFrom, ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFrom to AFrom + ACount - 1 do
  begin
    FLines.Add(AMark + ALines[mIndex]);
  end;
end;

function TDiffWriter.ToArray: TArray<string>;
begin
  Result := FLines.ToArray;
end;

{ Texte }

/// <summary>Die Zeilen der Blöcke ABlocks aus AText hintereinander.</summary>
function Slice(const AText: string; const ABlocks: TArray<TAtlasStructureLines>): TArray<string>;
var
  mLines: TArray<string>;
  mBlock: TAtlasStructureLines;
begin
  Result := nil;
  mLines := TTextLines.SplitLines(AText);
  for mBlock in ABlocks do
  begin
    Result := Result + Copy(mLines, mBlock.First - 1, mBlock.Last - mBlock.First + 1);
  end;
end;

/// <summary>Zeilenunterschied von AOld nach ANew ohne Kopfzeilen; leer, wenn gleich.</summary>
function DiffLines(const AOld, ANew: TArray<string>): TArray<string>;
var
  mWriter: TDiffWriter;
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
  mDone: Integer;
begin
  Result := nil;
  mHunks := TTextDiff.Hunks(AOld, ANew);
  if mHunks = nil then
  begin
    Exit;
  end;
  mWriter := TDiffWriter.Create(ANew);
  try
    mDone := 0;
    for mHunk in mHunks do
    begin
      mWriter.Equal(mDone, mHunk.NewStart);
      mWriter.Changed(cOldMark, AOld, mHunk.OldStart, mHunk.OldCount);
      mWriter.Changed(cNewMark, ANew, mHunk.NewStart, mHunk.NewCount);
      mDone := mHunk.NewStart + mHunk.NewCount;
    end;
    mWriter.Equal(mDone, Length(ANew));
    Result := mWriter.ToArray;
  finally
    mWriter.Free;
  end;
end;

/// <summary>Kommt der Bezeichner AName (in Kleinbuchstaben) als ganzes Wort in ALine vor?</summary>
function HasIdentifier(const ALine, AName: string): Boolean;
var
  mLine: string;
  mPos: Integer;
begin
  Result := False;
  mLine := ALine.ToLower;
  mPos := Pos(AName, mLine);
  while (mPos > 0) and not Result do
  begin
    Result := not TTextChars.IsIdentChar(TTextChars.CharAt(mLine, mPos - 1)) and
      not TTextChars.IsIdentChar(TTextChars.CharAt(mLine, mPos + AName.Length));
    mPos := PosEx(AName, mLine, mPos + 1);
  end;
end;

/// <summary>Erste Zeile von AText mit dem Bezeichner AName, ab 1; 0, wenn er fehlt.</summary>
function FirstPlaceOf(const AText, AName: string): Integer;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := 0;
  mLines := TTextLines.SplitLines(AText);
  mIndex := 0;
  while (Result = 0) and (mIndex < Length(mLines)) do
  begin
    Inc(mIndex);
    if HasIdentifier(mLines[mIndex - 1], AName.ToLower) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Zeilen von AText mit dem Bezeichner AName, davor ihre Nummer; höchstens cMaxPlaces.</summary>
function PlacesOf(const AText, AName: string): TArray<string>;
var
  mLines: TArray<string>;
  mFound: TList<string>;
  mIndex: Integer;
begin
  mLines := TTextLines.SplitLines(AText);
  mFound := TList<string>.Create;
  try
    for mIndex := 0 to High(mLines) do
    begin
      if (mFound.Count < cMaxPlaces) and HasIdentifier(mLines[mIndex], AName.ToLower) then
      begin
        mFound.Add(Format('%6d  %s', [mIndex + 1, mLines[mIndex].TrimLeft]));
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

/// <summary>Angezeigter Name: alter und neuer, wenn sie verschieden sind.</summary>
function NameText(const AChange: TAtlasStructureChange): string;
begin
  Result := AChange.Name;
  if AChange.Kind = TAtlasStructureChangeKind.IdentifierRenamed then
  begin
    Result := AChange.NewName;
  end;
  if AChange.OldName <> '' then
  begin
    Result := AChange.OldName + cArrow + Result;
  end;
end;

/// <summary>„verschoben nach Kasse.Bon.pas, Rumpf gleich“, mit neuem Namen, wenn er dort anders heißt.</summary>
function MovedText(const AChange: TAtlasStructureChange): string;
const
  cBody: array[Boolean] of TAtlasStructureTextId = (TAtlasStructureTextId.BodySame, TAtlasStructureTextId.BodyChanged);
var
  mUnit: string;
  mBody: string;
begin
  mUnit := ExtractFileName(AChange.TargetUnit.Replace('/', PathDelim));
  mBody := UiText(cBody[AChange.BodyChanged]);
  if (AChange.TargetName = '') or SameText(AChange.TargetName, AChange.Name) then
  begin
    Result := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.MovedToUnit, [mUnit, mBody]);
  end
  else
  begin
    Result := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.MovedToUnitAs, [mUnit, AChange.TargetName, mBody]);
  end;
end;

/// <summary>„geändert und in der Datei verschoben (+3 −1), private → public“; ein nur anderer Ort steht allein.
/// </summary>
function ChangedText(const AChange: TAtlasStructureChange): string;
const
  cTexts: array[Boolean, Boolean] of TAtlasStructureTextId = (
    (TAtlasStructureTextId.Changed, TAtlasStructureTextId.ChangedAndMoved),
    (TAtlasStructureTextId.Renamed, TAtlasStructureTextId.RenamedAndMoved));
var
  mPlace: string;
begin
  mPlace := '';
  if AChange.OldPlace <> '' then
  begin
    mPlace := AChange.OldPlace + cArrow + AChange.Place;
  end;
  Result := TAtlasStructureTexts.Fmt(cTexts[AChange.Kind = TAtlasStructureChangeKind.Renamed, AChange.Relocated],
    [AChange.AddedLines, AChange.RemovedLines]);
  if mPlace <> '' then
  begin
    if (AChange.AddedLines + AChange.RemovedLines = 0) and not AChange.Relocated then
    begin
      Result := mPlace;
    end
    else
    begin
      Result := Result + ', ' + mPlace;
    end;
  end;
end;

/// <summary>Was sich am Element geändert hat, in Worten.</summary>
function ChangeText(const AChange: TAtlasStructureChange): string;
begin
  Result := '';
  case AChange.Kind of
    TAtlasStructureChangeKind.Changed, TAtlasStructureChangeKind.Renamed:
      Result := ChangedText(AChange);
    TAtlasStructureChangeKind.Added:
      Result := UiText(TAtlasStructureTextId.Added);
    TAtlasStructureChangeKind.Removed:
      Result := UiText(TAtlasStructureTextId.Removed);
    TAtlasStructureChangeKind.Moved:
      Result := UiText(TAtlasStructureTextId.Moved);
    TAtlasStructureChangeKind.MovedToUnit:
      Result := MovedText(AChange);
    TAtlasStructureChangeKind.IdentifierRenamed:
      if AChange.Places = 1 then
      begin
        Result := UiText(TAtlasStructureTextId.OnePlace);
      end
      else
      begin
        Result := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.ManyPlaces, [AChange.Places]);
      end;
  end;
end;

{ Protokoll }

/// <summary>Zeilenblöcke aus dem Feld AName: [von, bis, …].</summary>
function LinesFrom(AItem: TJSONObject; const AName: string): TArray<TAtlasStructureLines>;
var
  mItems: TArray<Integer>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Ints(AItem, AName);
  Result := nil;
  SetLength(Result, Length(mItems) div 2);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].First := mItems[2 * mIndex];
    Result[mIndex].Last := mItems[2 * mIndex + 1];
  end;
end;

/// <summary>Eine Änderung aus der Antwort; eine unbekannte Art zählt als geändert.</summary>
function ChangeFrom(AItem: TJSONObject): TAtlasStructureChange;
begin
  Result := Default(TAtlasStructureChange);
  Result.Kind := TAtlasStructureChangeKind(Max(0, IndexStr(TJsonRead.Text(AItem, 'kind'), cKinds)));
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.OldName := TJsonRead.Text(AItem, 'oldName');
  Result.NewName := TJsonRead.Text(AItem, 'newName');
  Result.AddedLines := TJsonRead.IntOr(AItem, 'added', 0);
  Result.RemovedLines := TJsonRead.IntOr(AItem, 'removed', 0);
  Result.Relocated := TJsonRead.Flag(AItem, 'relocated');
  Result.Place := TJsonRead.Text(AItem, 'place');
  Result.OldPlace := TJsonRead.Text(AItem, 'oldPlace');
  Result.TargetUnit := TJsonRead.Text(AItem, 'targetUnit');
  Result.TargetName := TJsonRead.Text(AItem, 'targetName');
  Result.TargetLine := TJsonRead.IntOr(AItem, 'targetLine', 0);
  Result.BodyChanged := TJsonRead.Flag(AItem, 'bodyChanged');
  Result.Places := TJsonRead.IntOr(AItem, 'places', 0);
  Result.OldLines := LinesFrom(AItem, cOld);
  Result.NewLines := LinesFrom(AItem, cNew);
  Result.OldLine := TJsonRead.IntOr(AItem, 'oldFrom', 0);
  Result.NewLine := TJsonRead.IntOr(AItem, 'newFrom', 0);
end;

/// <summary>Beide Fassungen als Base64 in AItem; mit BOM, damit der Server Umlaute nicht in der ANSI-Codepage liest.
/// </summary>
procedure AddTexts(AItem: TJSONObject; const AOld, ANew: string);
var
  mBase64: TBase64Encoding;
begin
  // Ohne Zeilenumbrüche: TNetEncoding.Base64 bricht nach 76 Zeichen um.
  mBase64 := TBase64Encoding.Create(0);
  try
    AItem.AddPair(cOld, mBase64.EncodeBytesToString(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AOld)));
    AItem.AddPair(cNew, mBase64.EncodeBytesToString(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(ANew)));
  finally
    mBase64.Free;
  end;
end;

{ TAtlasStructureCompareView }

class function TAtlasStructureCompareView.Arguments(const AVersions: TAtlasStructureVersions;
  const AUnits: TArray<TAtlasStructureUnit>): string;
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mUnits: TJSONArray;
  mUnitItem: TJSONObject;
  mUnit: TAtlasStructureUnit;
begin
  mList := TJSONArray.Create;
  mItem := TJSONObject.Create;
  mList.AddElement(mItem);
  AddTexts(mItem, AVersions.Old.Text, AVersions.New.Text);
  mUnits := TJSONArray.Create;
  mItem.AddPair('units', mUnits);
  for mUnit in AUnits do
  begin
    mUnitItem := TJSONObject.Create;
    mUnits.AddElement(mUnitItem);
    mUnitItem.AddPair('file', mUnit.FileName);
    AddTexts(mUnitItem, mUnit.OldText, mUnit.NewText);
  end;
  Result := TJsonBuild.TextAndFree(mList);
end;

class function TAtlasStructureCompareView.Parse(const AText: string; out AAnswer: TAtlasStructureAnswer): Boolean;
var
  mAnswer: TJSONObject;
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AAnswer := Default(TAtlasStructureAnswer);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Items(mAnswer, 'changes') <> nil;
    AAnswer.Parsed := TJsonRead.Flag(mAnswer, 'parsed');
    AAnswer.Unchanged := TJsonRead.IntOr(mAnswer, 'unchanged', 0);
    mItems := TJsonRead.Objects(mAnswer, 'changes');
    SetLength(AAnswer.Changes, Length(mItems));
    for mIndex := 0 to High(mItems) do
    begin
      AAnswer.Changes[mIndex] := ChangeFrom(mItems[mIndex]);
    end;
  finally
    mAnswer.Free;
  end;
end;

class function TAtlasStructureCompareView.CanCompare(const AVersions: TAtlasStructureVersions): Boolean;
begin
  // Sicherungen des Verlaufs heißen anders (Kasse.Main.pas.~12~): Eine der beiden Dateien genügt.
  Result := TTextNames.IsPascalFile(AVersions.New.FileName) or TTextNames.IsPascalFile(AVersions.Old.FileName);
end;

class function TAtlasStructureCompareView.Matching(const AChanges: TAtlasStructureChanges;
  const ASearch: string): TAtlasStructureChanges;
var
  mChange: TAtlasStructureChange;
  mFound: TList<TAtlasStructureChange>;
  mSearch: string;
begin
  mSearch := ASearch.Trim;
  mFound := TList<TAtlasStructureChange>.Create;
  try
    for mChange in AChanges do
    begin
      if (mSearch = '') or ContainsText(NameText(mChange) + #10 + ChangeText(mChange), mSearch) then
      begin
        mFound.Add(mChange);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TAtlasStructureCompareView.Cells(const AChange: TAtlasStructureChange): TArray<string>;
begin
  Result := TArray<string>.Create(cMarks[AChange.Kind], NameText(AChange), ChangeText(AChange));
end;

class function TAtlasStructureCompareView.Key(const AChange: TAtlasStructureChange): string;
begin
  // Zwei generische Typen können gleich heißen: Die Lage unterscheidet sie.
  Result := string.Join('|', TArray<string>.Create(cKinds[AChange.Kind], NameText(AChange),
    AChange.OldLine.ToString, AChange.NewLine.ToString));
end;

class function TAtlasStructureCompareView.Summary(const AAnswer: TAtlasStructureAnswer): string;
begin
  if AAnswer.Changes = nil then
  begin
    Result := UiText(TAtlasStructureTextId.NoChanges);
  end
  else if Length(AAnswer.Changes) = 1 then
  begin
    Result := UiText(TAtlasStructureTextId.OneChange);
  end
  else
  begin
    Result := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.ManyChanges, [Integer(Length(AAnswer.Changes))]);
  end;
  if AAnswer.Unchanged > 0 then
  begin
    Result := Result + cDot + TAtlasStructureTexts.Fmt(TAtlasStructureTextId.Unchanged, [AAnswer.Unchanged]);
  end;
end;

class function TAtlasStructureCompareView.Heading(const AVersions: TAtlasStructureVersions): string;
var
  mFile: string;
begin
  mFile := AVersions.New.FileName;
  if mFile = '' then
  begin
    mFile := AVersions.Old.FileName;
  end;
  Result := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.Heading, [ExtractFileName(mFile.Replace('/', PathDelim)),
    AVersions.Old.Caption, AVersions.New.Caption]);
end;

class function TAtlasStructureCompareView.TryPlace(const AVersions: TAtlasStructureVersions;
  const AChange: TAtlasStructureChange; out APlace: TAtlasStructurePlace): Boolean;
begin
  APlace.FileName := AVersions.New.FileName;
  APlace.Line := AChange.NewLine;
  if AChange.Kind = TAtlasStructureChangeKind.IdentifierRenamed then
  begin
    APlace.Line := FirstPlaceOf(AVersions.New.Text, AChange.NewName);
  end
  else if AChange.Kind = TAtlasStructureChangeKind.MovedToUnit then
  begin
    APlace.FileName := AChange.TargetUnit;
    APlace.Line := AChange.TargetLine;
  end;
  Result := APlace.Line > 0;
end;

class function TAtlasStructureCompareView.Details(const AVersions: TAtlasStructureVersions;
  const AChange: TAtlasStructureChange): string;
var
  mTitle: string;
  mLines: TArray<string>;
begin
  if AChange.Kind = TAtlasStructureChangeKind.IdentifierRenamed then
  begin
    mTitle := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.PlacesOf, [NameText(AChange)]);
    mLines := PlacesOf(AVersions.New.Text, AChange.NewName);
  end
  else
  begin
    mTitle := TAtlasStructureTexts.Fmt(TAtlasStructureTextId.DiffOf, [NameText(AChange)]);
    mLines := DiffLines(Slice(AVersions.Old.Text, AChange.OldLines), Slice(AVersions.New.Text, AChange.NewLines));
    if mLines = nil then
    begin
      mLines := TArray<string>.Create(UiText(TAtlasStructureTextId.SameLines));
    end;
  end;
  Result := mTitle + sLineBreak + sLineBreak + string.Join(sLineBreak, mLines);
end;

class function TAtlasStructureCompareView.WholeDiff(const AVersions: TAtlasStructureVersions): string;
var
  mLines: TArray<string>;
begin
  mLines := DiffLines(TTextLines.SplitLines(AVersions.Old.Text), TTextLines.SplitLines(AVersions.New.Text));
  if mLines = nil then
  begin
    mLines := TArray<string>.Create(UiText(TAtlasStructureTextId.SameLines));
  end;
  Result := string.Join(sLineBreak, mLines);
end;

end.
