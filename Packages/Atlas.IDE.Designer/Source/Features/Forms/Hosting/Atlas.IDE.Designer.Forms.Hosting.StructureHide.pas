/// <summary>Symbole nichtvisueller Komponenten auf der Formularfläche für das Fenster „Atlas-Struktur“ aus- und
/// einblenden.</summary>
/// <remarks>
/// Symbole nichtvisueller Komponenten auf der Formularfläche für das Fenster „Atlas-Struktur“ (#609,
/// designer.structureHideOnForm) aus- und wieder einblenden: über den Befehl der IDE „Nichtvisuelle Komponenten
/// ausblenden“ (ToggleNonVisualComponentVisibilityCommand). Der Befehl schaltet eine Umgebungsoption für jeden
/// Designer; mit einem Datenmodul oder einem halb auf- bzw. abgebauten Designer stürzt die IDE dabei ab. Want merkt
/// daher nur den Wunsch, Apply führt ihn im Takt aus, sobald ein visuelles Formular seit dem vorigen Takt
/// unverändert im Designer steht (Schritte in TAtlasModelLogic.StructureHide). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.StructureHide;

interface

uses
  System.SysUtils;

type
  /// <summary>Symbole auf der Formularfläche über den Befehl der IDE aus- und wieder einblenden, nur wenn ein
  /// visuelles Formular fertig im Designer steht.</summary>
  TAtlasIdeStructureHide = class
  private
    FOnMessage: TProc<string>;
    /// <summary>Atlas hat ausgeblendet und stellt beim Schließen zurück.</summary>
    FHid: Boolean;
    /// <summary>Symbole sollen ausgeblendet sein (Fenster offen und Einstellung an).</summary>
    FWanted: Boolean;
    FPending: Boolean;
    /// <summary>Wurzel des Designers beim vorigen Versuch; nur verglichen, nie benutzt.</summary>
    FSettledRoot: Pointer;
    /// <summary>Ein visuelles Formular steht fertig im Designer, seit dem vorigen Aufruf dasselbe (AFinal: ohne
    /// diesen Vergleich, beim Entladen).</summary>
    function DesignerSettled(AFinal: Boolean): Boolean;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AOnMessage: TProc<string>);
    /// <summary>Wunsch merken; ausgeführt wird erst mit Apply.</summary>
    procedure Want(AHidden: Boolean);
    /// <summary>Vorgemerktes Aus- bzw. Einblenden ausführen, wenn der Designer es zulässt; sonst vorgemerkt
    /// lassen (außer AFinal).</summary>
    procedure Apply(AFinal: Boolean);
    /// <summary>Wunsch noch nicht umgesetzt: Der Takt läuft weiter, auch bei verstecktem Fenster.</summary>
    function Pending: Boolean;
  end;

implementation

uses
  System.Classes,
  System.Actions,
  Vcl.ActnList,
  Vcl.Controls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.ModelLogic;

const
  cHideAction = 'ToggleNonVisualComponentVisibilityCommand';

function FindHideAction: TContainedAction;
var
  mServices: INTAServices;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if SameText(mServices.ActionList.Actions[mIndex].Name, cHideAction) then
    begin
      Exit(mServices.ActionList.Actions[mIndex]);
    end;
  end;
end;

{ TAtlasIdeStructureHide }

constructor TAtlasIdeStructureHide.Create(const AOnMessage: TProc<string>);
begin
  inherited Create;
  FOnMessage := AOnMessage;
end;

procedure TAtlasIdeStructureHide.Want(AHidden: Boolean);
begin
  FWanted := AHidden;
  FPending := FWanted <> FHid;
  // Der Designer muss ab jetzt zwei Takte lang derselbe sein.
  FSettledRoot := nil;
end;

function TAtlasIdeStructureHide.Pending: Boolean;
begin
  Result := FPending;
end;

function TAtlasIdeStructureHide.DesignerSettled(AFinal: Boolean): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mPrevious: Pointer;
begin
  mPrevious := FSettledRoot;
  FSettledRoot := nil;
  // Nur ein visuelles Formular oder ein Frame: Ein Datenmodul besteht ganz aus nichtvisuellen Komponenten.
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not (mRoot is TWinControl) or
    ([csLoading, csReading, csDestroying] * mRoot.ComponentState <> []) then
  begin
    Exit(False);
  end;
  FSettledRoot := mRoot;
  Result := AFinal or (mPrevious = Pointer(mRoot));
end;

procedure TAtlasIdeStructureHide.Apply(AFinal: Boolean);
var
  mAction: TContainedAction;
  mState: TAtlasStructureHideState;
begin
  if not FPending then
  begin
    Exit;
  end;
  FPending := False;
  mAction := FindHideAction;
  if not (mAction is TCustomAction) then
  begin
    if FWanted then
    begin
      FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StHideMissing));
    end;
    Exit;
  end;
  mState := Default(TAtlasStructureHideState);
  mState.Wanted := FWanted;
  mState.Hid := FHid;
  mState.Settled := DesignerSettled(AFinal);
  if mState.Settled then
  begin
    mAction.Update;
    // Checked = ausgeblendet.
    mState.Checked := TCustomAction(mAction).Checked;
    mState.Enabled := mAction.Enabled;
  end;
  case TAtlasModelLogic.StructureHide.Step(mState) of
    TAtlasStructureHideStep.Execute:
      begin
        // Arbeit der IDE (alle offenen Designer), nicht von Atlas Structure.
        TAtlasGuard.RunIde(
          procedure
          begin
            mAction.Execute;
          end);
        FHid := FWanted;
      end;
    TAtlasStructureHideStep.Forget:
      begin
        FHid := False;
      end;
    TAtlasStructureHideStep.Wait:
      begin
        FPending := not AFinal;
      end;
  end;
end;

end.
