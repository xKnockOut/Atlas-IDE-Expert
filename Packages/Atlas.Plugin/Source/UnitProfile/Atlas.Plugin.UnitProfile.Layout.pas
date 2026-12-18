/// <summary>Rechnungen des Reiters „Atlas“ (#2654) ohne VCL und OTA: gezeigte Datei, Abschnitte und Spalten.</summary>
/// <remarks>
/// Reiter „Atlas“ (#2654), Rechnungen ohne VCL und OTA:
/// - IsPascalFile: Der Reiter gehört zu .pas, .dpr und .dpk.
/// - ProfileFile: Für den Editor der .dpr/.dpk nennt die IDE die Projektdatei (.dproj) des Moduls; der Reiter zeigt
///   dann die Pascal-Datei unter den Dateien des Moduls.
/// - editor.unitTab.sections nennt die gezeigten Abschnitte kommagetrennt (findings, metrics, tests, dependencies,
///   docs); Normalize behält nur bekannte Kennungen in fester Reihenfolge, jede einmal. Der Kopf (head) steht nicht
///   in der Einstellung und ist immer da, solange ein Modul ihn liefert.
/// - Arrange ordnet die angemeldeten Abschnitte nach Vorgabe-Reihenfolge, dann Kennung, und lässt abgewählte weg.
/// - Sorted ordnet die Zeilen eines Abschnitts nach Schwere (Fehler, fehlgeschlagen, Zyklus, Warnung, Hinweis, Info,
///   bestanden, ohne), dann Zeile, dann Text.
/// - Columns: zwei Spalten ab cTwoColumnWidth Pixeln Breite, sonst untereinander.
/// </remarks>
unit Atlas.Plugin.UnitProfile.Layout;

interface

uses
  Atlas.Plugin.UnitProfile.Contract;

type
  TAtlasUnitProfileLayout = record
  public const
    cHead = 'head';
    cFindings = 'findings';
    cMetrics = 'metrics';
    cTests = 'tests';
    cDependencies = 'dependencies';
    cDocs = 'docs';
    /// <summary>Vorgabe von editor.unitTab.sections.</summary>
    cAllSections = 'findings,metrics,tests,dependencies,docs';
    /// <summary>Ab dieser Breite (Pixel, unskaliert) zwei Spalten.</summary>
    cTwoColumnWidth = 720;
  public
    /// <summary>True für .pas, .dpr und .dpk.</summary>
    class function IsPascalFile(const AFileName: string): Boolean; static;
    /// <summary>Datei, die der Reiter zeigt: AFileName, wenn es eine Pascal-Datei ist, sonst die erste unter
    /// AModuleFiles (Projekt: .dproj → .dpr bzw. .dpk); '' ohne.</summary>
    class function ProfileFile(const AFileName: string; const AModuleFiles: TArray<string>): string; static;
    /// <summary>Bekannte Kennungen aus ASetting, in fester Reihenfolge, jede einmal, kommagetrennt.</summary>
    class function Normalize(const ASetting: string): string; static;
    /// <summary>Wird der Abschnitt AId mit ASetting gezeigt? head immer.</summary>
    class function Shows(const AId, ASetting: string): Boolean; static;
    /// <summary>Indizes in AInfos der gezeigten Abschnitte in ihrer Reihenfolge.</summary>
    class function Arrange(const AInfos: TAtlasUnitProfileSectionInfos; const ASetting: string): TArray<Integer>;
      static;
    /// <summary>AItems nach Schwere, Zeile und Text.</summary>
    class function Sorted(const AItems: TAtlasUnitProfileItems): TAtlasUnitProfileItems; static;
    /// <summary>1 oder 2 Spalten bei AWidth Pixeln (unskaliert).</summary>
    class function Columns(AWidth: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections;

const
  cSettingIds: array[0..4] of string = (TAtlasUnitProfileLayout.cFindings, TAtlasUnitProfileLayout.cMetrics,
    TAtlasUnitProfileLayout.cTests, TAtlasUnitProfileLayout.cDependencies, TAtlasUnitProfileLayout.cDocs);
  /// <summary>Rang je Zeichen, kleiner zuerst.</summary>
  cMarkRank: array[TAtlasUnitProfileMark] of Integer = (7, 0, 3, 4, 5, 6, 1, 2);

function ListOf(const ASetting: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := ASetting.Split([',']);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Trim(Result[mIndex]);
  end;
end;

function Contains(const AList: TArray<string>; const AId: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem, AId);
  end;
end;

{ TAtlasUnitProfileLayout }

class function TAtlasUnitProfileLayout.IsPascalFile(const AFileName: string): Boolean;
var
  mExt: string;
begin
  mExt := ExtractFileExt(AFileName).ToLower;
  Result := (mExt = '.pas') or (mExt = '.dpr') or (mExt = '.dpk');
end;

class function TAtlasUnitProfileLayout.ProfileFile(const AFileName: string;
  const AModuleFiles: TArray<string>): string;
var
  mFile: string;
begin
  if IsPascalFile(AFileName) then
  begin
    Exit(AFileName);
  end;
  Result := '';
  for mFile in AModuleFiles do
  begin
    if IsPascalFile(mFile) then
    begin
      Exit(mFile);
    end;
  end;
end;

class function TAtlasUnitProfileLayout.Normalize(const ASetting: string): string;
var
  mList, mKept: TArray<string>;
  mId: string;
  mCount: Integer;
begin
  mList := ListOf(ASetting);
  mKept := nil;
  SetLength(mKept, Length(cSettingIds));
  mCount := 0;
  for mId in cSettingIds do
  begin
    if Contains(mList, mId) then
    begin
      mKept[mCount] := mId;
      Inc(mCount);
    end;
  end;
  SetLength(mKept, mCount);
  Result := string.Join(',', mKept);
end;

class function TAtlasUnitProfileLayout.Shows(const AId, ASetting: string): Boolean;
begin
  Result := SameText(AId, cHead) or Contains(ListOf(ASetting), AId);
end;

class function TAtlasUnitProfileLayout.Arrange(const AInfos: TAtlasUnitProfileSectionInfos;
  const ASetting: string): TArray<Integer>;
var
  mList: TList<Integer>;
  mIndex: Integer;
begin
  mList := TList<Integer>.Create;
  try
    for mIndex := 0 to High(AInfos) do
    begin
      if Shows(AInfos[mIndex].Id, ASetting) then
      begin
        mList.Add(mIndex);
      end;
    end;
    mList.Sort(TComparer<Integer>.Construct(
      function(const ALeft, ARight: Integer): Integer
      begin
        Result := AInfos[ALeft].Order - AInfos[ARight].Order;
        if Result = 0 then
        begin
          Result := CompareText(AInfos[ALeft].Id, AInfos[ARight].Id);
        end;
        if Result = 0 then
        begin
          Result := ALeft - ARight;
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasUnitProfileLayout.Sorted(const AItems: TAtlasUnitProfileItems): TAtlasUnitProfileItems;
var
  mOrder: TArray<Integer>;
  mIndex: Integer;
begin
  mOrder := nil;
  SetLength(mOrder, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mOrder[mIndex] := mIndex;
  end;
  TArray.Sort<Integer>(mOrder, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := cMarkRank[AItems[ALeft].Mark] - cMarkRank[AItems[ARight].Mark];
      if Result = 0 then
      begin
        Result := AItems[ALeft].Line - AItems[ARight].Line;
      end;
      if Result = 0 then
      begin
        Result := CompareText(AItems[ALeft].Text, AItems[ARight].Text);
      end;
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
  Result := nil;
  SetLength(Result, Length(mOrder));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mIndex] := AItems[mOrder[mIndex]];
  end;
end;

class function TAtlasUnitProfileLayout.Columns(AWidth: Integer): Integer;
begin
  Result := 1;
  if AWidth >= cTwoColumnWidth then
  begin
    Result := 2;
  end;
end;

end.
