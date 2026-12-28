/// <summary>Projekte im Baum des Doku-Fensters (atlas/docTree): Umfang und Projekte eines Baums.</summary>
/// <remarks>
/// Host-Rolle Core: Projekte im Baum des Doku-Fensters (atlas/docTree, #2430).
/// - Scope: Umfang eines Baums aus den Projekten und ihren Dateien. Nur ein älterer Baum desselben Umfangs darf als
///   "stale" kommen (TDocTreeJob); nach einem Projektwechsel zeigte er sonst die Units des vorigen Projekts.
/// - Contains prüft, ob das Projekt, das die IDE erwartet ("expectedProject"), schon geladen ist.
/// - AddTo hängt an den Baum "projects": je Projekt der Gruppe Datei, Name, Abdeckung und die Namen seiner Units in
///   der Reihenfolge des Baums. Das Fenster gruppiert danach (Projekte oben, Units darunter; eine Unit mehrerer
///   Projekte steht unter jedem) und erkennt, ob der Baum schon zum Projekt der IDE passt.
/// Eine Unit gehört zu einem Projekt, wenn eine seiner Dateien so heißt (Unit-Name = Dateiname ohne Endung).</remarks>
unit Core.DocBrowser.Projects;

interface

uses
  System.JSON;

type
  /// <summary>Projekt eines Arbeitsbereichs: .dproj, Name und Pascal-Dateien.</summary>
  TDocTreeProject = record
    FileName: string;
    Name: string;
    Files: TArray<string>;
  end;

  TDocTreeProjects = class
  public
    /// <summary>Umfang der Projekte AProjects: gleich, solange dieselben Projekte mit denselben Dateien geladen
    /// sind.</summary>
    class function Scope(const AProjects: TArray<TDocTreeProject>): string; static;
    /// <summary>Steht das erwartete Projekt AExpected der IDE ('' = keins erwartet) unter AProjects? Ohne Projekte
    /// im Arbeitsbereich (Ordner ohne Projekt) gilt der Baum als passend. Sonst antwortet atlas/docTree "pending",
    /// bis der Server das Projekt geladen hat, statt den Baum der vorigen Projekte zu liefern.</summary>
    class function Contains(const AProjects: TArray<TDocTreeProject>; const AExpected: string): Boolean; static;
    /// <summary>Hängt "projects" an ATree ("units" mit name, total, documented); Projekte ohne Datei fallen weg.
    /// </summary>
    class procedure AddTo(ATree: TJSONObject; const AProjects: TArray<TDocTreeProject>); static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.DocBrowser.Model;

type
  TUnitCount = record
    Order: Integer;
    Name: string;
    Total: Integer;
    Documented: Integer;
  end;

class function TDocTreeProjects.Contains(const AProjects: TArray<TDocTreeProject>;
  const AExpected: string): Boolean;
var
  mProject: TDocTreeProject;
begin
  Result := (AExpected = '') or (Length(AProjects) = 0);
  for mProject in AProjects do
  begin
    if TPathKeys.Same(mProject.FileName, AExpected) then
    begin
      Result := True;
    end;
  end;
end;

class function TDocTreeProjects.Scope(const AProjects: TArray<TDocTreeProject>): string;
var
  mProject: TDocTreeProject;
begin
  Result := '';
  for mProject in AProjects do
  begin
    Result := Result + TPathKeys.KeyOf(mProject.FileName) + #10 + UpperCase(string.Join(#10, mProject.Files)) + #10#10;
  end;
end;

/// <summary>Units des Baums nach Namen (groß geschrieben), mit ihrer Stelle im Baum.</summary>
procedure ReadUnits(ATree: TJSONObject; AUnits: TDictionary<string, TUnitCount>);
var
  mItems: TJSONArray;
  mIndex: Integer;
  mItem: TJSONObject;
  mCount: TUnitCount;
begin
  mItems := TJsonRead.Items(ATree, 'units');
  if mItems = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not (mItems.Items[mIndex] is TJSONObject) then
    begin
      Continue;
    end;
    mItem := TJSONObject(mItems.Items[mIndex]);
    mCount := Default(TUnitCount);
    mCount.Order := mIndex;
    mCount.Name := TJsonRead.Text(mItem, 'name');
    mCount.Total := TJsonRead.Int(mItem, 'total');
    mCount.Documented := TJsonRead.Int(mItem, 'documented');
    AUnits.AddOrSetValue(UpperCase(mCount.Name), mCount);
  end;
end;

/// <summary>Units des Baums, die zu den Dateien AFiles gehören, in der Reihenfolge des Baums.</summary>
function UnitsOf(const AFiles: TArray<string>; AUnits: TDictionary<string, TUnitCount>): TArray<TUnitCount>;
var
  mFileName: string;
  mCount: TUnitCount;
  mSeen: TDictionary<string, Boolean>;
  mList: TList<TUnitCount>;
  mComparer: IComparer<TUnitCount>;
begin
  mSeen :=TDictionary<string, Boolean>.Create;
  mList := TList<TUnitCount>.Create;
  try
    for mFileName in AFiles do
    begin
      if AUnits.TryGetValue(UpperCase(ChangeFileExt(ExtractFileName(mFileName), '')), mCount) and
        not mSeen.ContainsKey(UpperCase(mCount.Name)) then
      begin
        mSeen.Add(UpperCase(mCount.Name), True);
        mList.Add(mCount);
      end;
    end;
    // Reihenfolge des Baums; die Stelle ist eindeutig. Vergleicher erst in eine Interface-Variable: Direkt an den
    // const-Parameter von Sort übergeben, gibt Delphi das Objekt nie frei (Leck).
    mComparer := TDelegatedComparer<TUnitCount>.Create(
      function(const ALeft, ARight: TUnitCount): Integer
      begin
        Result := ALeft.Order - ARight.Order;
      end);
    mList.Sort(mComparer);
    Result := mList.ToArray;
  finally
    mList.Free;
    mSeen.Free;
  end;
end;

/// <summary>Eintrag eines Projekts für "projects".</summary>
function ProjectItem(const AProject: TDocTreeProject; AUnits: TDictionary<string, TUnitCount>): TJSONObject;
var
  mNames: TJSONArray;
  mCount: TUnitCount;
  mTotal, mDocumented: Integer;
begin
  mNames := TJSONArray.Create;
  mTotal := 0;
  mDocumented := 0;
  for mCount in UnitsOf(AProject.Files, AUnits) do
  begin
    mNames.Add(mCount.Name);
    Inc(mTotal, mCount.Total);
    Inc(mDocumented, mCount.Documented);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('file', AProject.FileName);
  Result.AddPair('name', AProject.Name);
  Result.AddPair('total', TJSONNumber.Create(mTotal));
  Result.AddPair('documented', TJSONNumber.Create(mDocumented));
  Result.AddPair('percent', TDocBrowser.Percent(mDocumented, mTotal));
  Result.AddPair('units', mNames);
end;

class procedure TDocTreeProjects.AddTo(ATree: TJSONObject; const AProjects: TArray<TDocTreeProject>);
var
  mUnits: TDictionary<string, TUnitCount>;
  mItems: TJSONArray;
  mProject: TDocTreeProject;
begin
  if ATree = nil then
  begin
    Exit;
  end;
  mUnits := TDictionary<string, TUnitCount>.Create;
  try
    ReadUnits(ATree, mUnits);
    mItems := TJSONArray.Create;
    for mProject in AProjects do
    begin
      if mProject.FileName <> '' then
      begin
        mItems.AddElement(ProjectItem(mProject, mUnits));
      end;
    end;
    ATree.AddPair('projects', mItems);
  finally
    mUnits.Free;
  end;
end;

end.
