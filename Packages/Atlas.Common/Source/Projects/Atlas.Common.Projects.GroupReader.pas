/// <summary>Liest die Delphi-Projekte einer Projektgruppe (.groupproj, #648).</summary>
/// <remarks>
/// Die Datei ist ein MSBuild-Projekt; jedes Projekt steht als &lt;Projects Include="…"&gt; in einer ItemGroup, relativ
/// zum Ordner der Gruppe. Übernommen werden nur Delphi-Projekte (.dproj), in Dateireihenfolge und ohne Duplikate; auf
/// Wunsch auch C++-Projekte (.cbproj) für den, der die ganze Gruppe baut.</remarks>
unit Atlas.Common.Projects.GroupReader;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ein Projekt der Gruppe in der Reihenfolge der Datei (#557).</summary>
  TGroupProjMember = record
    /// <summary>Eintrag Include wie in der Datei.</summary>
    Include: string;
    /// <summary>Absoluter Pfad der .dproj.</summary>
    FileName: string;
    /// <summary>Eingetragene Abhängigkeiten (absolute Pfade der .dproj).</summary>
    Dependencies: TArray<string>;
  end;

  TGroupProjReader = class
  public
    /// <summary>Projekte (.dproj) aus AText der Gruppe AFileName mit ihren eingetragenen Abhängigkeiten, je Datei
    /// einmal, in Dateireihenfolge; mit AWithCpp auch C++-Projekte (.cbproj). EProjectError bei ungültigem
    /// XML.</summary>
    class function ReadMembers(const AFileName, AText: string; AWithCpp: Boolean = False):
      TArray<TGroupProjMember>; static;
    /// <summary>Absolute Pfade der Delphi-Projekte aus AText der Gruppe AFileName. EProjectError bei ungültigem
    /// XML.</summary>
    class function Read(const AFileName, AText: string): TArray<string>; static;
    /// <summary>Liest die Datei von der Platte (Kodierung wird erkannt) und wertet sie aus.</summary>
    class function Load(const AFileName: string; const AEncodings: IFileEncodings): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Contract,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.Internals.Xml,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TGroupReaderText = (RootElementProjectExpected);

const
  cTexts: array[TGroupReaderText] of TAtlasText = (
    (De: '%s: Wurzelelement <Project> erwartet'; En: '%s: root element <Project> expected'));

{$SCOPEDENUMS OFF}

/// <summary>Abhängigkeiten (Dependencies) eines Projects-Eintrags als absolute Pfade.</summary>
function DependenciesOf(AItem: TXmlElement; const ADirectory: string): TArray<string>;
var
  mElement: TXmlElement;
  mName: string;
begin
  Result := nil;
  mElement := AItem.Find('Dependencies');
  if mElement <> nil then
  begin
    for mName in TProjectPaths.SplitList(Trim(mElement.Text)) do
    begin
      Result := Result + [TProjectPaths.Combine(ADirectory, Trim(mName))];
    end;
  end;
end;

/// <summary>Projekte mit einer Endung aus AExtensions aus einer ItemGroup, relativ zu ADirectory aufgelöst und je Datei
/// einmal.</summary>
procedure AddProjects(AGroup: TXmlElement; const ADirectory: string; const AExtensions: TArray<string>;
  AFound: TList<TGroupProjMember>; ASeen: TDictionary<string, Boolean>);
var
  mIndex: Integer;
  mItem: TXmlElement;
  mInclude, mFileName: string;
  mMember: TGroupProjMember;
begin
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    mItem := AGroup[mIndex];
    mInclude := Trim(mItem.Attribute('Include'));
    if (mItem.Name <> 'Projects') or not MatchText(TProjectPaths.Extension(mInclude), AExtensions) then
    begin
      Continue;
    end;
    mFileName := TProjectPaths.Combine(ADirectory, mInclude);
    if not ASeen.ContainsKey(TPathKeys.KeyOf(mFileName)) then
    begin
      ASeen.Add(TPathKeys.KeyOf(mFileName), True);
      mMember.Include := mInclude;
      mMember.FileName := mFileName;
      mMember.Dependencies := DependenciesOf(mItem, ADirectory);
      AFound.Add(mMember);
    end;
  end;
end;

{ TGroupProjReader }

class function TGroupProjReader.Read(const AFileName, AText: string): TArray<string>;
var
  mMember: TGroupProjMember;
begin
  Result := nil;
  for mMember in ReadMembers(AFileName, AText) do
  begin
    Result := Result + [mMember.FileName];
  end;
end;

class function TGroupProjReader.ReadMembers(const AFileName, AText: string; AWithCpp: Boolean):
  TArray<TGroupProjMember>;
var
  mExtensions: TArray<string>;
  mRoot: TXmlElement;
  mIndex: Integer;
  mDirectory: string;
  mFound: TList<TGroupProjMember>;
  mSeen: TDictionary<string, Boolean>;
begin
  try
    mRoot := TXmlReader.Parse(AText);
  except
    on E: EXmlError do
      Exception.RaiseOuterException(EProjectError.CreateFmt('%s: %s', [AFileName, E.Message]));
  end;
  mExtensions := ['.dproj'];
  if AWithCpp then
  begin
    mExtensions := mExtensions + ['.cbproj'];
  end;
  mDirectory := TProjectPaths.DirectoryOf(AFileName);
  mFound := TList<TGroupProjMember>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    if mRoot.Name <> 'Project' then
    begin
      raise EProjectError.CreateFmt(cTexts[TGroupReaderText.RootElementProjectExpected].Text, [AFileName]);
    end;
    for mIndex := 0 to mRoot.ChildCount - 1 do
    begin
      if mRoot[mIndex].Name = 'ItemGroup' then
      begin
        AddProjects(mRoot[mIndex], mDirectory, mExtensions, mFound, mSeen);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mSeen.Free;
    mFound.Free;
    mRoot.Free;
  end;
end;

class function TGroupProjReader.Load(const AFileName: string; const AEncodings: IFileEncodings): TArray<string>;
var
  mFileFormat: TFileFormat;
begin
  Result := Read(AFileName, TFileEncoding.LoadFromFile(AFileName, AEncodings, mFileFormat));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.GroupReader', cTexts);

end.
