/// <summary>Aktion der IDE hinter Strg+H im Formular-Designer für den Knopf der Designer-Leiste.</summary>
/// <remarks>
/// Aktion der IDE hinter Strg+H im Formular-Designer (nicht sichtbare Komponenten ein- und ausblenden) für den Knopf
/// der Designer-Leiste (Atlas.IDE.Designer.Forms.Hosting.Bar): finden, Zustand lesen, auslösen. Die Aktionsliste der
/// IDE hat Tausende Einträge, der Takt der Leiste fragt fünfmal je Sekunde; der Index der Aktion wird deshalb gemerkt.
/// Auslösen läuft über TAtlasGuard.RunIde: Die IDE blendet dabei in allen offenen Designern um, und diese Zeit
/// gehört im Diagnosebericht nicht der Designer-Leiste.
/// Den Zustand liest State nur nach einer Meldung des Designers, nach dem eigenen Auslösen oder spätestens nach
/// cFullMs neu (Update der IDE-Aktion bei großen Formularen, #3504); ein Umschalten über Strg+H zeigt der Knopf
/// damit spätestens nach einer Sekunde.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.NonVisualAction;

interface

uses
  System.Actions,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

type
  TAtlasIdeNonVisualAction = class
  private const
    cName = 'ToggleNonVisualComponentVisibilityCommand';
    cFullMs = 1000;
  private
    FIndex: Integer;
    FLogged: Boolean;
    FChanges: TAtlasDesignerChanges;
    FKnown: Boolean;
    FHas: Boolean;
    FEnabled: Boolean;
    FPressed: Boolean;
    /// <summary>Aktion der IDE; nil, wenn es sie nicht gibt.</summary>
    function Find: TContainedAction;
  public
    /// <summary>Legt die Suche ohne gemerkte Aktion an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>False, wenn die IDE die Aktion nicht hat. Sonst nach Update der Aktion AEnabled und APressed
    /// (eingeschaltet = nicht sichtbare Komponenten ausgeblendet); bei einer Aktion ohne diese Angaben bleiben
    /// beide unverändert.</summary>
    function State(var AEnabled, APressed: Boolean): Boolean;
    /// <summary>Löst die Aktion aus, wenn sie eingeschaltet ist; False, wenn die IDE sie nicht hat.</summary>
    function Toggle: Boolean;
  end;

implementation

uses
  System.SysUtils,
  Vcl.ActnList,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeNonVisualAction }

constructor TAtlasIdeNonVisualAction.Create;
begin
  inherited Create;
  FIndex := -1;
  FChanges := TAtlasDesignerChanges.Create;
end;

destructor TAtlasIdeNonVisualAction.Destroy;
begin
  FChanges.Free;
  inherited Destroy;
end;

function TAtlasIdeNonVisualAction.Find: TContainedAction;
var
  mServices: INTAServices;
  mList: TCustomActionList;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  mList := mServices.ActionList;
  if (FIndex >= 0) and (FIndex < mList.ActionCount) and SameText(mList.Actions[FIndex].Name, cName) then
  begin
    Exit(mList.Actions[FIndex]);
  end;
  FIndex := -1;
  for mIndex := 0 to mList.ActionCount - 1 do
  begin
    if SameText(mList.Actions[mIndex].Name, cName) then
    begin
      FIndex := mIndex;
      Exit(mList.Actions[mIndex]);
    end;
  end;
  if not FLogged then
  begin
    FLogged := True;
    TAtlasGuard.Log('Designer-Leiste: IDE-Aktion ' + cName + ' nicht gefunden');
  end;
end;

function TAtlasIdeNonVisualAction.State(var AEnabled, APressed: Boolean): Boolean;
var
  mAction: TContainedAction;
begin
  if not FKnown or FChanges.Due('', cFullMs) then
  begin
    FKnown := True;
    FEnabled := AEnabled;
    FPressed := APressed;
    mAction := Find;
    FHas := mAction <> nil;
    if FHas then
    begin
      mAction.Update;
      if mAction is TCustomAction then
      begin
        FEnabled := TCustomAction(mAction).Enabled;
        FPressed := TCustomAction(mAction).Checked;
      end;
    end;
  end;
  Result := FHas;
  if Result then
  begin
    AEnabled := FEnabled;
    APressed := FPressed;
  end;
end;

function TAtlasIdeNonVisualAction.Toggle: Boolean;
var
  mAction: TContainedAction;
begin
  FKnown := False;
  mAction := Find;
  Result := mAction <> nil;
  if not Result then
  begin
    Exit;
  end;
  mAction.Update;
  if (mAction is TCustomAction) and not TCustomAction(mAction).Enabled then
  begin
    Exit;
  end;
  // Die IDE blendet die Symbole in allen offenen Designern um: Arbeit der IDE, nicht der Designer-Leiste.
  TAtlasGuard.RunIde(
    procedure
    begin
      mAction.Execute;
    end);
end;

end.
