unit Core.UsesContext.Tests;

// Umfeld der uses-Liste: Einstellungen des Ordners, Gruppen nach Fundort, Units zu einem Bezeichner aus Index und
// Namensindex der Bibliothek.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Core.UsesContext;

type
  [TestFixture]
  TCoreUsesContextTests = class
  private
    FWorkspace: TCoreUsesWorkspace;
    function WorkspaceOf(const AUri: string): TCoreUsesWorkspace;
    function NewServices: TCoreUsesContextServices;
    /// <summary>Dienste mit der Unit Bekannt im Index, der offenen VCL-Unit cVclUri und dem Namensindex AUnits.
    /// </summary>
    function LibraryServices(const AUnits: TArray<TLibraryNameUnit>): TCoreUsesContextServices;
    /// <summary>Units, die ContextOf für AName in cVclUri vorschlägt.</summary>
    function Suggested(const AServices: TCoreUsesContextServices; const AName: string): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich bleibt das Umfeld leer, Index-Abfragen sind trotzdem gesetzt.</summary>
    [Test]
    procedure EmptyWithoutWorkspace;
    /// <summary>„Unit einbinden“ kennt auch Units, die nur im Namensindex der Bibliothek stehen (#4020), passend zum
    /// Framework der Datei; was der Index kennt, auch als Mitglied, geht vor.</summary>
    [Test]
    procedure SuggestsUnitsFromLibraryNames;
    /// <summary>Höchstens zehn Units je Name aus dem Namensindex, RTL und VCL zuerst (#4020).</summary>
    [Test]
    procedure LimitsUnitsFromLibraryNames;
    /// <summary>#4338: Units, die der Compiler nicht findet, schlägt „Unit einbinden“ nicht vor.</summary>
    [Test]
    procedure SkipsUnitsTheCompilerMisses;
    /// <summary>Nach Herkunft gliedern (#2794) nur, wenn sortiert wird; die Gruppe folgt dem Fundort der Datei.
    /// </summary>
    [Test]
    procedure GroupsByOriginOnlyWhenSorting;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Contract;

const
  cVclUri = 'file:///C:/P/Fenster.pas';
  cVclText = 'unit Fenster;'#10'interface'#10'uses Vcl.Forms;'#10'implementation'#10'end.';
  cKnownText = 'unit Bekannt;'#10'interface'#10'type'#10'  TFoo = class'#10'    procedure Encode;'#10'  end;'#10 +
    'procedure Vorhanden;'#10'implementation'#10'end.';

/// <summary>Bibliotheks-Unit AUnitName mit einer Routine je Name aus ANames.</summary>
function LibraryUnit(const AUnitName: string; const ANames: TArray<string>): TLibraryNameUnit;
var
  mIndex: Integer;
begin
  Result := Default(TLibraryNameUnit);
  Result.UnitName := AUnitName;
  Result.FileName := 'C:\Lib\' + AUnitName + '.pas';
  SetLength(Result.Names, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result.Names[mIndex].Name := ANames[mIndex];
    Result.Names[mIndex].Kind := TIndexSymbolKind.Routine;
  end;
end;

{ TCoreUsesContextTests }

function TCoreUsesContextTests.WorkspaceOf(const AUri: string): TCoreUsesWorkspace;
begin
  Result := FWorkspace;
end;

function TCoreUsesContextTests.NewServices: TCoreUsesContextServices;
begin
  Result := Default(TCoreUsesContextServices);
  Result.WorkspaceOf := WorkspaceOf;
end;

function TCoreUsesContextTests.LibraryServices(const AUnits: TArray<TLibraryNameUnit>): TCoreUsesContextServices;
var
  mNames: TLibraryNames;
begin
  Result := NewServices;
  Result.Index := TSymbolIndex.Create;
  Result.Index.AddUnit(TIndexExtractor.ExtractText(cKnownText, 'C:\P\Bekannt.pas', nil));
  Result.Documents := TDocumentStore.Create;
  Result.Documents.Open(cVclUri, 'delphi', 1, cVclText);
  mNames := TLibraryNameIndex.Snapshot(AUnits);
  Result.LibraryNamesFor :=
    function(const AUri: string): TLibraryNames
    begin
      Result := mNames;
    end;
end;

function TCoreUsesContextTests.Suggested(const AServices: TCoreUsesContextServices; const AName: string): string;
var
  mUses: TCoreUsesContext;
  mContext: TUsesContext;
begin
  mUses := TCoreUsesContext.Create(AServices);
  try
    Assert.IsTrue(mUses.ContextOf(cVclUri, mContext));
    Result := string.Join(' ', mContext.Suggesting(AName));
  finally
    mUses.Free;
  end;
end;

procedure TCoreUsesContextTests.TearDown;
begin
  FWorkspace := Default(TCoreUsesWorkspace);
end;

procedure TCoreUsesContextTests.SuggestsUnitsFromLibraryNames;
var
  mServices: TCoreUsesContextServices;
begin
  mServices := LibraryServices(TArray<TLibraryNameUnit>.Create(
    LibraryUnit('Fremd', TArray<string>.Create('ShellExecute', 'Vorhanden', 'Encode')),
    LibraryUnit('FMX.Werkzeug', TArray<string>.Create('ShellExecute')),
    LibraryUnit('Winapi.ShellAPI', TArray<string>.Create('ShellExecute'))));
  Assert.AreEqual('Winapi.ShellAPI Fremd', Suggested(mServices, 'shellexecute'));
  Assert.AreEqual('Bekannt', Suggested(mServices, 'Vorhanden'));
  Assert.AreEqual('', Suggested(mServices, 'Encode'));
  Assert.AreEqual('', Suggested(mServices, 'Unbekannt'));
  mServices.LibraryNamesFor := nil;
  Assert.AreEqual('', Suggested(mServices, 'ShellExecute'));
end;

procedure TCoreUsesContextTests.LimitsUnitsFromLibraryNames;
var
  mUnits: TArray<TLibraryNameUnit>;
  mIndex: Integer;
begin
  SetLength(mUnits, 13);
  for mIndex := 0 to 11 do
  begin
    mUnits[mIndex] := LibraryUnit('F' + IntToStr(mIndex), TArray<string>.Create('Laden'));
  end;
  mUnits[12] := LibraryUnit('System.Laden', TArray<string>.Create('Laden'));
  Assert.AreEqual('System.Laden F0 F1 F2 F3 F4 F5 F6 F7 F8', Suggested(LibraryServices(mUnits), 'Laden'));
end;

procedure TCoreUsesContextTests.SkipsUnitsTheCompilerMisses;
var
  mServices: TCoreUsesContextServices;
  mUnit: TUnitIndex;
begin
  mServices := LibraryServices(TArray<TLibraryNameUnit>.Create(
    LibraryUnit('ToolsAPI', TArray<string>.Create('ShellExecute')),
    LibraryUnit('Winapi.ShellAPI', TArray<string>.Create('ShellExecute'))));
  mUnit := TIndexExtractor.ExtractText('unit Quelle; interface procedure Geladen; implementation end.',
    'C:\BDS\source\Quelle.pas', nil);
  mUnit.Library_ := True;
  mServices.Index.AddUnit(mUnit);
  mServices.UnitUsableFor :=
    function(const AUri: string): TUnitUsableFunc
    begin
      Result :=
        function(const AUnitName: string): Boolean
        begin
          Result := AUnitName = 'Winapi.ShellAPI';
        end;
    end;
  Assert.AreEqual('Winapi.ShellAPI', Suggested(mServices, 'ShellExecute'), 'Namensindex');
  Assert.AreEqual('', Suggested(mServices, 'Geladen'), 'Index');
  Assert.AreEqual('Bekannt', Suggested(mServices, 'Vorhanden'), 'Projekt-Unit ohne Prüfung');
end;

procedure TCoreUsesContextTests.EmptyWithoutWorkspace;
var
  mUses: TCoreUsesContext;
  mContext: TUsesContext;
begin
  mUses := TCoreUsesContext.Create(NewServices);
  try
    Assert.IsTrue(mUses.ContextOf('file:///tmp/B.pas', mContext));
    Assert.AreEqual(0, Integer(Length(mContext.Keep)));
    Assert.AreEqual(0, Integer(Length(mContext.Namespaces)));
    Assert.IsTrue(Assigned(mContext.Info));
  finally
    mUses.Free;
  end;
end;

procedure TCoreUsesContextTests.GroupsByOriginOnlyWhenSorting;
var
  mServices: TCoreUsesContextServices;
  mUses: TCoreUsesContext;
  mOrder: TUsesRewrite;
begin
  mServices := LibraryServices(nil);
  mServices.UnitFileOf :=
    function(const AUri, AFileName: string): TUsesUnitFile
    begin
      Result := Default(TUsesUnitFile);
      Result.Origin := TUsesFileOrigin.OwnProject;
    end;
  FWorkspace.SortByOrigin := True;
  mUses := TCoreUsesContext.Create(mServices);
  try
    Assert.IsFalse(Assigned(mUses.OrderOf(cVclUri).GroupOf), 'ohne Sortieren');
    FWorkspace.Sort := True;
    mOrder := mUses.OrderOf(cVclUri);
    Assert.IsTrue(mOrder.Sort and Assigned(mOrder.DeclaredOf) and Assigned(mOrder.GroupOf));
    Assert.AreEqual(Ord(TUsesGroup.Project), Ord(mOrder.GroupOf('Bekannt')), 'eigenes Projekt');
    Assert.AreEqual(Ord(TUsesGroup.Framework), Ord(mOrder.GroupOf('Vcl.Forms')), 'ohne Index nach dem Namen');
  finally
    mUses.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreUsesContextTests);

end.
