/// <summary>Leiste der Merge-Risiken über TAtlasEscapeBar oben im Code-Editor jedes Editorfensters.</summary>
/// <remarks>
/// Leiste der Merge-Risiken (#3637) über TAtlasEscapeBar: oben im Code-Editor jedes Editorfensters, bis sie jemand
/// schließt oder zusammengeführt wird. Die IDE sperrt Leisten bei jedem Wechsel des Reiters, und neue Editorfenster
/// haben noch keine: Refresh gibt sie frei bzw. legt sie an, eingereiht, denn beim Ereignis ist der Wechsel noch
/// nicht fertig. Sie steht womöglich länger, darum bleibt Esc frei. Klicks gehen eingereiht an
/// den Rückruf: Der Klick kann die Leiste entfernen, sie steht dann aber noch in ihrem MouseUp.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.ToolsApi.EditorBars.Escape,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>IAtlasMergeRisksBar in den Editorfenstern der IDE.</summary>
  TAtlasIdeMergeRisksBar = class(TInterfacedObject, IAtlasMergeRisksBar)
  private
    /// <summary>Eine Leiste je Editorfenster.</summary>
    FBars: TAtlasEscapeBar;
    /// <summary>Gezeigter Stand, auch für später geöffnete Editorfenster.</summary>
    FView: TAtlasMergeRiskBarView;
    /// <summary>Rückruf aus Show; nil nach Hide.</summary>
    FOnButton: TProc<TAtlasMergeRiskButton>;
    /// <summary>Legt die Leiste für ein Editorfenster mit Farben und Stand an.</summary>
    function NewBar: TControl;
    /// <summary>Farben der IDE und gezeigten Stand auf ABar anwenden.</summary>
    procedure Apply(ABar: TControl);
    /// <summary>Leisten aller Editorfenster anlegen bzw. einordnen und auffrischen.</summary>
    procedure Arrange;
    /// <summary>Reicht den Klick eingereiht an den Rückruf, falls er dann noch gilt.</summary>
    procedure Clicked(AButton: TAtlasMergeRiskButton);
  public
    /// <summary>Bereitet die Leiste vor; sie erscheint erst mit Show.</summary>
    constructor Create;
    /// <summary>Entfernt die Leisten aus allen Editorfenstern.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Show(const AView: TAtlasMergeRiskBarView; const AOnButton: TProc<TAtlasMergeRiskButton>);
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure Refresh;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

{ TAtlasIdeMergeRisksBar }

constructor TAtlasIdeMergeRisksBar.Create;
begin
  inherited Create;
  FBars := TAtlasEscapeBar.Create('Merge-Risiken', TAtlasFeature.Status,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := NewBar;
    end, nil);
end;

destructor TAtlasIdeMergeRisksBar.Destroy;
begin
  FreeAndNil(FBars);
  inherited Destroy;
end;

function TAtlasIdeMergeRisksBar.NewBar: TControl;
var
  mView: TAtlasMergeRisksBarView;
  mHost: TAtlasEditorBarHost;
begin
  mHost := FBars.Host;
  mView := TAtlasMergeRisksBarView.Create(nil);
  mView.OnButton := Clicked;
  mView.OnDisabled := mHost.Disabled;
  Apply(mView);
  Result := mView;
end;

procedure TAtlasIdeMergeRisksBar.Apply(ABar: TControl);
var
  mView: TAtlasMergeRisksBarView;
begin
  mView := ABar as TAtlasMergeRisksBarView;
  mView.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mView.SetView(FView);
end;

procedure TAtlasIdeMergeRisksBar.Arrange;
begin
  FBars.Show(
    procedure(ABar: TControl)
    begin
      Apply(ABar);
    end);
end;

procedure TAtlasIdeMergeRisksBar.Clicked(AButton: TAtlasMergeRiskButton);
begin
  FBars.Post(
    procedure
    var
      mOnButton: TProc<TAtlasMergeRiskButton>;
    begin
      // Eigene Referenz: Hide im Rückruf gibt FOnButton frei.
      mOnButton := FOnButton;
      if Assigned(mOnButton) then
      begin
        mOnButton(AButton);
      end;
    end);
end;

procedure TAtlasIdeMergeRisksBar.Show(const AView: TAtlasMergeRiskBarView;
  const AOnButton: TProc<TAtlasMergeRiskButton>);
begin
  FView := AView;
  FOnButton := AOnButton;
  Arrange;
end;

procedure TAtlasIdeMergeRisksBar.Hide;
begin
  FOnButton := nil;
  FBars.Hide;
end;

procedure TAtlasIdeMergeRisksBar.Refresh;
begin
  if not FBars.Showing then
  begin
    Exit;
  end;
  FBars.Post(
    procedure
    begin
      // Inzwischen geschlossen: nicht wieder zeigen.
      if FBars.Showing then
      begin
        Arrange;
      end;
    end);
end;

end.
