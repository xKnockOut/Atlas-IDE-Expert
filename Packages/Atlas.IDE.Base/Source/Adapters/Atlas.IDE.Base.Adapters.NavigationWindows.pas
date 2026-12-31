/// <summary>Fenster und Leisten der Navigation für die Editor-Funktionen.</summary>
/// <remarks>
/// IAtlasNavigationWindows (#2929): Schnellöffnen, Vorschau, Meldungen, Brotkrumenleiste, Trennzeilen und Gegenstück.
/// Die Abläufe liegen im Hosting der Features Commands, Peek und Outline; die Shell reicht sie als
/// TAtlasNavigationWindowsHooks herein. Die Meldungen kommen direkt aus Atlas.ToolsApi.Notifications.Service.</remarks>
unit Atlas.IDE.Base.Adapters.NavigationWindows;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Navigation;

type
  /// <summary>Abläufe hinter IAtlasNavigationWindows; alle Felder sind gesetzt.</summary>
  TAtlasNavigationWindowsHooks = record
    ShowQuickOpen: TProc;
    PeekDefinition: TProc;
    PeekReferences: TProc;
    FocusBreadcrumbs: TProc;
    AppendSectionLine: TProc;
    ToggleCounterpart: TProc;
  end;

  TAtlasIdeNavigationWindows = class(TInterfacedObject, IAtlasNavigationWindows)
  private
    FHooks: TAtlasNavigationWindowsHooks;
  public
    /// <summary>Navigation über die Abläufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasNavigationWindowsHooks);
    /// <inheritdoc/>
    procedure ShowQuickOpen;
    /// <inheritdoc/>
    procedure PeekDefinition;
    /// <inheritdoc/>
    procedure PeekReferences;
    /// <inheritdoc/>
    procedure ShowNotifications;
    /// <inheritdoc/>
    procedure FocusBreadcrumbs;
    /// <inheritdoc/>
    procedure AppendSectionLine;
    /// <inheritdoc/>
    procedure ToggleCounterpart;
  end;

implementation

uses
  Atlas.ToolsApi.Notifications.Service;

{ TAtlasIdeNavigationWindows }

constructor TAtlasIdeNavigationWindows.Create(const AHooks: TAtlasNavigationWindowsHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasIdeNavigationWindows.ShowQuickOpen;
begin
  FHooks.ShowQuickOpen();
end;

procedure TAtlasIdeNavigationWindows.PeekDefinition;
begin
  FHooks.PeekDefinition();
end;

procedure TAtlasIdeNavigationWindows.PeekReferences;
begin
  FHooks.PeekReferences();
end;

procedure TAtlasIdeNavigationWindows.ShowNotifications;
begin
  TAtlasIdeNotifications.ShowList;
end;

procedure TAtlasIdeNavigationWindows.FocusBreadcrumbs;
begin
  FHooks.FocusBreadcrumbs();
end;

procedure TAtlasIdeNavigationWindows.AppendSectionLine;
begin
  FHooks.AppendSectionLine();
end;

procedure TAtlasIdeNavigationWindows.ToggleCounterpart;
begin
  FHooks.ToggleCounterpart();
end;

end.
