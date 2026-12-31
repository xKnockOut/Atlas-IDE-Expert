unit Atlas.Tests.EditingTestUnits;

// Testhilfe: Dienste für IEditingTestUnits mit einem Arbeitsbereich im Speicher, der ein Testprogramm nennt.

interface

uses
  Editing.Contract.TestUnits;

const
  /// <summary>Testprogramm des Arbeitsbereichs.</summary>
  cTestProgramFile = 'C:\P\Tests\Tests.dpr';

type
  TEditingTestUnitBench = class
  public
    /// <summary>Dienste mit leerem Index; AFound = False meldet keinen Arbeitsbereich, AProject ist
    /// testUnits.project.</summary>
    class function Services(AFound: Boolean; const AProject: string = ''): TEditingTestUnitServices; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Testing.TestUnits.Settings;

class function TEditingTestUnitBench.Services(AFound: Boolean; const AProject: string): TEditingTestUnitServices;
begin
  Result := Default(TEditingTestUnitServices);
  Result.Logger := TLogger.Create;
  Result.Documents := TDocumentStore.Create;
  Result.Index := TSymbolIndex.Create;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := SameText(AFileName, cTestProgramFile);
      if Result then
      begin
        AText := 'program Tests;'#10'uses'#10'  DUnitX.TestFramework;'#10'begin'#10'end.';
      end;
    end;
  Result.WorkspaceOf :=
    function(const AFileName: string; out AWorkspace: TEditingTestWorkspace): Boolean
    var
      mSettings: TTestUnitSettings;
    begin
      AWorkspace := Default(TEditingTestWorkspace);
      AWorkspace.Settings := TServerSettings.Default;
      mSettings := TTestUnitSettings.From(AWorkspace.Settings);
      mSettings.Project := AProject;
      mSettings.StoreIn(AWorkspace.Settings);
      AWorkspace.Root := 'C:\P';
      AWorkspace.MainSources := TArray<string>.Create('C:\P\App.dpr', cTestProgramFile);
      Result := AFound;
    end;
end;

end.
