/// <summary>Setzt das Feature Gliederungsfenster zusammen: Fenster, Befehle und Gliederung in der
/// Strukturansicht.</summary>
/// <remarks>
/// Die Rechnungen kommen aus Providers und gehen beim Start an das Hosting: an das Seitenfenster (#537) und an die
/// Gliederung in der Strukturansicht der IDE (#2655).</remarks>
unit Atlas.IDE.Editor.Outline.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Outline.Contract,
  Atlas.IDE.Editor.Outline.Hosting.Service,
  Atlas.IDE.Editor.Outline.Hosting.StructureView;

type
  TAtlasOutlineComposition = record
  private class var
    FOutline: TAtlasIdeOutline;
    FStructureView: TAtlasIdeStructureView;
  public
    /// <summary>Seitenfenster anmelden; AServices und ASessionOf (darf nil sein) für die Aktionen, die den Code
    /// ändern. Den Stand der Gliederung hält TAtlasIdeOutlineCache (vorher installieren).</summary>
    class procedure Install(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>); static;
    /// <summary>Seitenfenster abmelden und freigeben.</summary>
    class procedure Uninstall; static;
    /// <summary>Einstellungen des Seitenfensters übernehmen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Seitenfenster neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasOutlineActions; static;
    /// <summary>Strukturansicht der IDE bedienen; AProblems (darf nil sein) für die Befundzahlen.</summary>
    class procedure StartStructureView(const AProblems: IAtlasProblemStore); static;
    /// <summary>Kontext der IDE zurückgeben.</summary>
    class procedure StopStructureView; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Contract.Plans,
  Atlas.IDE.Editor.Outline.Hosting.Window,
  Atlas.IDE.Editor.Outline.Providers.Plans;

/// <summary>Rechnungen für das Hosting; über das Ergebnis, damit ihre Zählung stimmt.</summary>
function NewPlans: IAtlasOutlinePlans;
begin
  Result := TAtlasOutlinePlanProvider.Create;
end;

{ TAtlasOutlineComposition }

class procedure TAtlasOutlineComposition.Install(const AServices: TAtlasOutlineServices;
  const ASessionOf: TFunc<TLspSession>);
begin
  FreeAndNil(FOutline);
  FOutline := TAtlasIdeOutline.Create(AServices, ASessionOf, NewPlans);
end;

class procedure TAtlasOutlineComposition.Uninstall;
begin
  FreeAndNil(FOutline);
  TAtlasIdeOutlineWindow.Release;
end;

class procedure TAtlasOutlineComposition.ApplySettings;
begin
  if FOutline <> nil then
  begin
    FOutline.ApplySettings;
  end;
end;

class procedure TAtlasOutlineComposition.ThemeChanged;
begin
  TAtlasIdeOutlineWindow.ApplyTheme;
end;

class function TAtlasOutlineComposition.Actions: TAtlasOutlineActions;
begin
  Result := Default(TAtlasOutlineActions);
  Result.ShowWindow :=
    procedure
    begin
      if FOutline <> nil then
      begin
        FOutline.ShowWindow;
      end;
    end;
end;

class procedure TAtlasOutlineComposition.StartStructureView(const AProblems: IAtlasProblemStore);
begin
  FreeAndNil(FStructureView);
  FStructureView := TAtlasIdeStructureView.Create(AProblems, NewPlans.Structure);
end;

class procedure TAtlasOutlineComposition.StopStructureView;
begin
  FreeAndNil(FStructureView);
end;

end.
