/// <summary>Dienste von Base für das Hosting des Designers (#3093).</summary>
/// <remarks>
/// Die Shell holt die Änderungen am Code (IAtlasCodeEdits), die Dienste des Hosts (IAtlasHostServices) und die Listen
/// im Ergebnisfenster (IAtlasResultsItems) aus der Registry von Base, reicht die laufende Serversitzung weiter, legt
/// Leerlauf-Wächter des Compilers über TAtlasIdeDesignerIdleGate an und reicht den Papierkorb des Änderungsprotokolls
/// weiter. Dazu holt sie die Logik des Features von dessen Komposition und die Fabrik der Surfaces. Alles zusammen ist
/// der TAtlasDesignerContext, den die Composition beim Anmelden holt. Ebenso meldet sie den Abschnitt im Optionsdialog
/// an.</remarks>
unit Atlas.IDE.Designer.Shell.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Hosting.Context;

type
  TAtlasDesignerShellServices = class
  public
    /// <summary>Kontext für die Werkzeuge: Logik des Features, Dienste von Base und Surfaces; der Aufrufer gibt ihn
    /// frei.</summary>
    class function NewContext: TAtlasDesignerContext; static;
    /// <summary>Meldet den Abschnitt „Editor“ über AScope an: je Optionsseite ein neuer. ALayoutNames liefert die
    /// Layouts der IDE, ADesktopLayouts findet darin das gespeicherte.</summary>
    class procedure ProvideSettings(const AScope: IAtlasModuleScope; const ADesktopLayouts: IAtlasDesktopLayouts;
      const ALayoutNames: TFunc<TArray<string>>); static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.HostServices,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Designer.Forms.Contract.Services,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.Undo.Changes,
  Atlas.IDE.Designer.Adapters.IdleGate,
  Atlas.IDE.Designer.Shell.Surfaces,
  Atlas.IDE.Designer.Forms.Composition,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.IDE.Designer.Forms.Hosting.SettingsSection;

/// <summary>Erster Anbieter von AService in der Registry von Base; nil ohne Anmeldung.</summary>
function FindService(const AService: TGUID): IInterface;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(AService) do
  begin
    Result := mItem;
    Exit;
  end;
end;

function FindCodeEdits: IAtlasCodeEdits;
begin
  Result := nil;
  Supports(FindService(IAtlasCodeEdits), IAtlasCodeEdits, Result);
end;

function FindHost: IAtlasHostServices;
begin
  Result := nil;
  Supports(FindService(IAtlasHostServices), IAtlasHostServices, Result);
end;

function FindResults: IAtlasResultsItems;
begin
  Result := nil;
  Supports(FindService(IAtlasResultsItems), IAtlasResultsItems, Result);
end;

function CurrentSession: TLspSession;
begin
  Result := TAtlasIdeHost.ActiveSession;
end;

function NewGate: IAtlasDesignerIdleGate;
begin
  Result := TAtlasIdeDesignerIdleGate.Create;
end;

procedure RecycleFile(const AFileName: string);
begin
  TAtlasIdeUndo.Recycle(AFileName);
end;

/// <summary>Dienste von Base: Änderungen am Code, Host, Ergebnislisten, Sitzung, Leerlauf-Wächter und Papierkorb.
/// </summary>
function NewServices: TAtlasDesignerServices;
begin
  Result := Default(TAtlasDesignerServices);
  Result.CodeEdits := FindCodeEdits;
  Result.Host := FindHost;
  Result.Results := FindResults;
  Result.Session := CurrentSession;
  Result.NewIdleGate := NewGate;
  Result.Recycle := RecycleFile;
end;

{ TAtlasDesignerShellServices }

class function TAtlasDesignerShellServices.NewContext: TAtlasDesignerContext;
begin
  Result := TAtlasDesignerContext.Create(NewDesignerLogic, NewServices, TAtlasDesignerShellSurfaces.Factory());
end;

class procedure TAtlasDesignerShellServices.ProvideSettings(const AScope: IAtlasModuleScope;
  const ADesktopLayouts: IAtlasDesktopLayouts; const ALayoutNames: TFunc<TArray<string>>);
var
  mLayouts: IAtlasDesktopLayouts;
  mNames: TFunc<TArray<string>>;
begin
  mLayouts := ADesktopLayouts;
  mNames := ALayoutNames;
  TAtlasSettingsSectionAdapter.ProvideFrom(AScope,
    function: TAtlasOptionsSection
    begin
      Result := TAtlasDesignerSettingsSection.Create(mLayouts, mNames);
    end);
end;

end.
