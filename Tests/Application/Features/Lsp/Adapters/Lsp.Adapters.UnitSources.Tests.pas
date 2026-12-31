unit Lsp.Adapters.UnitSources.Tests;

// Befehl atlas.server.unitSources (#2624): Bericht als JSON für die Units des Projekts oder die genannten, mit allen
// Fundorten, und der Fehler, wenn das Projekt nicht geladen ist.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Lsp.Contract.Projects;

type
  [TestFixture]
  TLspUnitSourcesTests = class
  private
    FIndex: ISymbolIndex;
    FLookup: IUnitLookup;
    FAsked: string;
    function Find: TLspUnitSourcesFind;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsTheUnitsTheProjectUses;
    [Test]
    procedure NamedUnitsReplaceTheUsedUnits;
    [Test]
    procedure AllAddsUnitsWithoutFindings;
    [Test]
    procedure ProjectArgumentIsPassedAsPath;
    [Test]
    procedure UnloadedProjectIsInvalidParams;
    [Test]
    procedure NoArgumentsAskForTheActiveProject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Projects.Providers.UnitLookup,
  Lsp.Adapters.UnitSources;

{ TLspUnitSourcesTests }

procedure TLspUnitSourcesTests.Setup;
var
  mUnit: TUnitIndex;
  mData: TUnitLookupSetup;
begin
  FAsked := '#';
  FIndex := TSymbolIndex.Create;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Main';
  mUnit.FileName := 'C:\P\Main.pas';
  mUnit.InterfaceUses := ['Eins', 'Zwei'];
  FIndex.AddUnit(mUnit);
  mData := Default(TUnitLookupSetup);
  mData.Project.FileName := 'C:\P\App.dproj';
  mData.Project.SearchPaths := ['C:\P\A', 'C:\P\B'];
  mData.LibraryKnown := True;
  mData.ListFiles :=
    function(AFolder: string): TArray<string>
    begin
      Result := nil;
      if SameText(AFolder, 'C:\P\A') then
      begin
        Result := ['C:\P\A\Eins.pas', 'C:\P\A\Zwei.pas'];
      end
      else if SameText(AFolder, 'C:\P\B') then
      begin
        Result := ['C:\P\B\Eins.pas'];
      end;
    end;
  FLookup := TUnitLookup.Create(mData);
end;

procedure TLspUnitSourcesTests.TearDown;
begin
  FAsked := '';
  FLookup := nil;
  FIndex := nil;
end;

function TLspUnitSourcesTests.Find: TLspUnitSourcesFind;
begin
  Result :=
    function(const AProject: string; out ALookup: IUnitLookup; out AIndex: ISymbolIndex): Boolean
    begin
      FAsked := AProject;
      ALookup := FLookup;
      AIndex := FIndex;
      Result := FLookup <> nil;
    end;
end;

procedure TLspUnitSourcesTests.ReportsTheUnitsTheProjectUses;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mAnswer := TLspUnitSources.Run(mArguments, Find());
    try
      Assert.AreEqual(Int64(2), mAnswer.GetValue<Int64>('examined'));
      Assert.AreEqual(Int64(1), mAnswer.GetValue<Int64>('issueCount'));
      Assert.AreEqual('Eins', ((mAnswer.GetValue('units') as TJSONArray).Items[0] as TJSONObject).GetValue<string>('unit'));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspUnitSourcesTests.NamedUnitsReplaceTheUsedUnits;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"units": ["Zwei"], "all": true}'));
    mAnswer := TLspUnitSources.Run(mArguments, Find());
    try
      Assert.AreEqual(Int64(1), mAnswer.GetValue<Int64>('examined'));
      Assert.AreEqual(Int64(0), mAnswer.GetValue<Int64>('issueCount'));
      Assert.AreEqual(Integer(1), Integer((mAnswer.GetValue('units') as TJSONArray).Count), 'all: auch ohne Befund');
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspUnitSourcesTests.AllAddsUnitsWithoutFindings;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"all": true}'));
    mAnswer := TLspUnitSources.Run(mArguments, Find());
    try
      Assert.AreEqual(Integer(2), Integer((mAnswer.GetValue('units') as TJSONArray).Count));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspUnitSourcesTests.ProjectArgumentIsPassedAsPath;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"project": "file:///C%3A/P/App.dproj"}'));
    TLspUnitSources.Run(mArguments, Find()).Free;
  finally
    mArguments.Free;
  end;
  Assert.IsTrue(Pos('App.dproj', FAsked) > 0, 'der Pfad: ' + FAsked);
  Assert.IsTrue(Pos('file:', FAsked) = 0, 'Pfad statt URI: ' + FAsked);
end;

procedure TLspUnitSourcesTests.UnloadedProjectIsInvalidParams;
var
  mArguments: TJSONArray;
  mCode: Integer;
begin
  FLookup := nil;
  mArguments := TJSONArray.Create;
  mCode := 0;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"project": "C:\\P\\Anders.dproj"}'));
    try
      TLspUnitSources.Run(mArguments, Find()).Free;
    except
      on E: EJsonRpcError do
      begin
        mCode := E.Code;
        Assert.IsTrue(Pos('Anders.dproj', E.Message) > 0);
      end;
    end;
  finally
    mArguments.Free;
  end;
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mCode);
end;

procedure TLspUnitSourcesTests.NoArgumentsAskForTheActiveProject;
begin
  TLspUnitSources.Run(nil, Find()).Free;
  Assert.AreEqual('', FAsked, 'leer = aktives Projekt');
end;

end.
