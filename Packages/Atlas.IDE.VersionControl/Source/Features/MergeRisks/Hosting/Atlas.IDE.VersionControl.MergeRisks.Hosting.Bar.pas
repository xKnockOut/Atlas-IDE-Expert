/// <summary>Leiste der Merge-Risiken oben im Code-Editor jedes Editorfensters.</summary>
/// <remarks>
/// Leiste der Merge-Risiken (#3637): eine Hinweisleiste (TAtlasNoticeBar) über TAtlasEscapeBar oben im Code-Editor
/// jedes Editorfensters, bis sie jemand schließt oder zusammengeführt wird; anders als die Leiste über erzeugten
/// Dateien hängt sie nicht an der Datei. Die IDE sperrt Leisten bei jedem Wechsel des Reiters, und neue
/// Editorfenster haben noch keine: Refresh gibt sie frei bzw. legt sie an, eingereiht, denn beim Ereignis ist der
/// Wechsel noch nicht fertig. Sie steht womöglich länger, darum bleibt Esc frei. Klicks gehen eingereiht an den
/// Rückruf: Der Klick kann die Leiste entfernen, sie steht dann aber noch in ihrem MouseUp.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.ToolsApi.EditorBars.Escape,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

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
    /// <summary>Reicht den Klick auf Knopf AIndex eingereiht an den Rückruf, falls er dann noch gilt.</summary>
    procedure Clicked(AIndex: Integer);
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
  Atlas.Vcl.Controls.NoticeBar,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions;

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
  mBar: TAtlasNoticeBar;
  mHost: TAtlasEditorBarHost;
begin
  mHost := FBars.Host;
  mBar := TAtlasNoticeBar.Create(nil);
  mBar.OnButton :=
    procedure(const AKey: string; AButton: Integer)
    begin
      Clicked(AButton);
    end;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Apply(mBar);
  Result := mBar;
end;

procedure TAtlasIdeMergeRisksBar.Apply(ABar: TControl);
var
  mBar: TAtlasNoticeBar;
begin
  mBar := ABar as TAtlasNoticeBar;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetView(TAtlasMergeRisksCaptions.Notice(FView));
end;

procedure TAtlasIdeMergeRisksBar.Arrange;
begin
  FBars.Show(
    procedure(ABar: TControl)
    begin
      Apply(ABar);
    end);
end;

procedure TAtlasIdeMergeRisksBar.Clicked(AIndex: Integer);
var
  mButton: TAtlasMergeRiskButton;
begin
  // Sofort bestimmen: Bis der Klick an der Reihe ist, kann die Leiste schon einen anderen Stand zeigen.
  mButton := TAtlasMergeRisksCaptions.Buttons(FView)[AIndex];
  FBars.Post(
    procedure
    var
      mOnButton: TProc<TAtlasMergeRiskButton>;
    begin
      // Eigene Referenz: Hide im Rückruf gibt FOnButton frei.
      mOnButton := FOnButton;
      if Assigned(mOnButton) then
      begin
        mOnButton(mButton);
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
