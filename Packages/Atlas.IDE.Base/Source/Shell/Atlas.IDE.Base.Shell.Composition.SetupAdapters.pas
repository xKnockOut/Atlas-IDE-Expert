/// <summary>Umgebung der Einrichtung für die Kompositionswurzel.</summary>
/// <remarks>
/// Was die Knöpfe der Einrichtung tun, ergänzt um die Haken anderer Features von Base (Tastenbelegung aus Commands,
/// Error Insight aus der Strukturansicht).</remarks>
unit Atlas.IDE.Base.Shell.Composition.SetupAdapters;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Setup.Checklist,
  Atlas.Plugin.Setup.Contract,
  Atlas.IDE.Base.Adapters.SetupEnvironment;

/// <summary>Was die Knöpfe der Einrichtung tun; AForgetKeys liest die Tasten beim nächsten Snapshot neu.</summary>
function SetupEnvironment(const AHooks: TAtlasSetupHooks; out AForgetKeys: TProc;
  out ASnapshot: TAtlasSetupSnapshot): IAtlasSetupEnvironment;

implementation

uses
  Atlas.IDE.Base.Setup.Hosting.Texts,
  Atlas.IDE.Base.Commands.Hosting.KeyMap,
  Atlas.ToolsApi.Editor.StructureSwitch;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur AEnvironment ein.</summary>
function ForgetKeysOf(AEnvironment: TAtlasIdeSetupEnvironment): TProc;
begin
  Result :=
    procedure
    begin
      AEnvironment.ForgetKeys;
    end;
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur AEnvironment ein.</summary>
function SnapshotOf(AEnvironment: TAtlasIdeSetupEnvironment): TAtlasSetupSnapshot;
begin
  Result :=
    function: TAtlasSetupInput
    begin
      Result := AEnvironment.Snapshot;
    end;
end;

/// <summary>Was die Einrichtung aus anderen Features von Base braucht: Tastenbelegung (Commands) und Error Insight
/// (Strukturansicht), dazu der Titel der Dateiauswahl.</summary>
procedure AddIdeHooks(var AHooks: TAtlasSetupHooks);
begin
  AHooks.ChooseTitle :=
    function: string
    begin
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupChooseTitle);
    end;
  AHooks.Keys :=
    function: TArray<TAtlasSetupKey>
    begin
      Result := TAtlasIdeKeyMap.SetupKeys;
    end;
  AHooks.ErrorInsight :=
    function: Boolean
    begin
      Result := TAtlasIdeStructureSwitch.ErrorInsight;
    end;
  AHooks.ErrorInsightChanged :=
    function: Boolean
    begin
      Result := TAtlasIdeStructureSwitch.ErrorInsightChanged;
    end;
  AHooks.SetErrorInsight :=
    function(AEnabled: Boolean): Boolean
    begin
      Result := TAtlasIdeStructureSwitch.SetErrorInsight(AEnabled);
    end;
end;

function SetupEnvironment(const AHooks: TAtlasSetupHooks; out AForgetKeys: TProc;
  out ASnapshot: TAtlasSetupSnapshot): IAtlasSetupEnvironment;
var
  mHooks: TAtlasSetupHooks;
  mEnvironment: TAtlasIdeSetupEnvironment;
begin
  mHooks := AHooks;
  AddIdeHooks(mHooks);
  mEnvironment := TAtlasIdeSetupEnvironment.Create(mHooks);
  Result := mEnvironment;
  AForgetKeys := ForgetKeysOf(mEnvironment);
  ASnapshot := SnapshotOf(mEnvironment);
end;

end.
