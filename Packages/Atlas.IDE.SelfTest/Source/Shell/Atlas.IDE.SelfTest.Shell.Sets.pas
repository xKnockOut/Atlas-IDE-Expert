/// <summary>Szenariensätze des Selbsttests: die Sätze aus Tests\Ide\Scenarios und der gewählte.</summary>
/// <remarks>
/// Szenariensätze des Selbsttests (#3638): die Sätze aus dem Ordner `Tests\Ide\Scenarios` und der gewählte. Neu lesen
/// behält die Wahl, wenn es den Satz noch gibt. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Shell.Sets;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasSelfTestSets = class
  private
    FItems: TArray<TAtlasScenarioSet>;
    FIndex: Integer;
  public
    /// <summary>Ohne Sätze und ohne Wahl (Index -1).</summary>
    constructor Create;
    /// <summary>Sätze aus dem Ordner AFolder lesen; der gewählte bleibt, wenn es ihn noch gibt, sonst der erste.
    /// Szenarien „je Modul“ werden auf AModules aufgeteilt (Kennungen der Module, die sich abmelden lassen).
    /// </summary>
    procedure Load(const AFolder: string; const AModules: TArray<string>);
    /// <summary>Satz AIndex wählen; False, wenn es ihn nicht gibt oder er schon gewählt ist.</summary>
    function Select(AIndex: Integer): Boolean;
    /// <summary>Index des Satzes mit der Kennung AId (ohne Groß- und Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Ist ein Satz gewählt?</summary>
    function HasCurrent: Boolean;
    /// <summary>Der gewählte Satz; leer ohne.</summary>
    function Current: TAtlasScenarioSet;
    /// <summary>Szenarien des gewählten Satzes; leer ohne.</summary>
    function Scenarios: TArray<TAtlasScenario>;
    /// <summary>Beschriftung je Satz für die Auswahl, mit der Zahl der Szenarien.</summary>
    function Captions: TArray<string>;
    /// <summary>Die gelesenen Sätze; Index zählt in dieser Liste.</summary>
    property Items: TArray<TAtlasScenarioSet> read FItems;
    /// <summary>Index des gewählten Satzes; -1 ohne.</summary>
    property Index: Integer read FIndex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Modules,
  Atlas.IDE.SelfTest.Scenarios.Reader;

{ TAtlasSelfTestSets }

constructor TAtlasSelfTestSets.Create;
begin
  inherited Create;
  FIndex := -1;
end;

procedure TAtlasSelfTestSets.Load(const AFolder: string; const AModules: TArray<string>);
var
  mOldId: string;
  mFound, mIndex: Integer;
begin
  mOldId := '';
  if HasCurrent then
  begin
    mOldId := Current.Id;
  end;
  FItems := TAtlasScenarioReader.ReadFolder(AFolder);
  for mIndex := 0 to High(FItems) do
  begin
    FItems[mIndex].Scenarios := TAtlasScenarioModules.Expand(FItems[mIndex].Scenarios, AModules);
  end;
  FIndex := -1;
  if Length(FItems) > 0 then
  begin
    FIndex := 0;
  end;
  mFound := -1;
  if mOldId <> '' then
  begin
    mFound := IndexOf(mOldId);
  end;
  if mFound >= 0 then
  begin
    FIndex := mFound;
  end;
end;

function TAtlasSelfTestSets.Select(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FItems)) and (AIndex <> FIndex);
  if Result then
  begin
    FIndex := AIndex;
  end;
end;

function TAtlasSelfTestSets.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FItems) do
  begin
    if SameText(FItems[mIndex].Id, AId) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

function TAtlasSelfTestSets.HasCurrent: Boolean;
begin
  Result := (FIndex >= 0) and (FIndex <= High(FItems));
end;

function TAtlasSelfTestSets.Current: TAtlasScenarioSet;
begin
  Result := Default(TAtlasScenarioSet);
  if HasCurrent then
  begin
    Result := FItems[FIndex];
  end;
end;

function TAtlasSelfTestSets.Scenarios: TArray<TAtlasScenario>;
begin
  Result := Current.Scenarios;
end;

function TAtlasSelfTestSets.Captions: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  for mIndex := 0 to High(FItems) do
  begin
    Result[mIndex] := TAtlasSelfTestHostingTexts.Fmt(TAtlasSelfTestHostingTextId.SetEntry,
      [FItems[mIndex].Title, Length(FItems[mIndex].Scenarios)]);
  end;
end;

end.
