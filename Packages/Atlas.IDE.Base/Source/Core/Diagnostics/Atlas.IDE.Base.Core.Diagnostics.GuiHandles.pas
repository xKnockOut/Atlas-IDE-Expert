/// <summary>Speicheranzeige der IDE: Zeile und Tooltip im Statusfeld für Adressraum, GDI- und USER-Objekte, einmaliger
/// Hinweis vor der Grenze.</summary>
/// <remarks>
/// Speicheranzeige der IDE (#4010): Der Takt misst, rechnet Anteil und Zuwachs seit dem ersten Messwert der Sitzung aus
/// und gibt die fertigen Texte an das Statusfeld. Ab diagnostics.handleWarnPercent (0 = aus) an der Grenze von GDI oder
/// USER erscheint genau ein Hinweis je Sitzung, nie als Dialog; der Kurztext im Statusfeld bleibt darüber gelb.
/// Fenster mit Leckverdacht (TAtlasHandleTrace, nur im Diagnosemodus) stehen am Ende des Tooltips.
/// Ohne Windows und VCL, nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.GuiHandles;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Core.Diagnostics.HandleTrace;

type
  /// <summary>Was das Statusfeld zeigt.</summary>
  TAtlasGuiHandleView = record
    /// <summary>Zeile im Fenster des Statusfelds.</summary>
    Text: string;
    /// <summary>Kurztext neben „Atlas“, z. B. „GDI 82 %“; '' unter der Schwelle.</summary>
    Summary: string;
    /// <summary>Mehrzeiliger Text im Tooltip.</summary>
    Hover: string;
    /// <summary>Schwelle erreicht: Zeile gelb.</summary>
    Critical: Boolean;
  end;

  /// <summary>Was die Anzeige von der IDE braucht; setzt die Shell.</summary>
  TAtlasGuiHandleHost = record
    Measure: TFunc<TAtlasGuiHandles>;
    /// <summary>Ortszeit, für „seit 13:00“.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Schwelle in Prozent der Grenze; 0 = kein Hinweis.</summary>
    WarnPercent: TFunc<Integer>;
    /// <summary>Fenster mit Leckverdacht.</summary>
    Growth: TFunc<TArray<TAtlasHandleGrowth>>;
    Show: TProc<TAtlasGuiHandleView>;
    /// <summary>Hinweis mit Titel und Text.</summary>
    Warn: TProc<string, string>;
  end;

  /// <summary>Speicheranzeige einer Sitzung.</summary>
  TAtlasGuiHandleMonitor = class
  private
    FHost: TAtlasGuiHandleHost;
    // Erster Messwert der Sitzung und seine Uhrzeit.
    FStart: TAtlasGuiHandles;
    FStartedAt: TDateTime;
    FWarned: Boolean;
    /// <summary>Ist die Schwelle bei GDI oder USER erreicht?</summary>
    function Critical(const AHandles: TAtlasGuiHandles): Boolean;
  public
    /// <summary>Anzeige mit den Zugängen AHost; gemessen wird erst mit Tick.</summary>
    constructor Create(const AHost: TAtlasGuiHandleHost);
    /// <summary>Takt: messen, anzeigen, bei Bedarf einmal warnen.</summary>
    procedure Tick;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Diagnostics.GuiHandlesTexts;

{ TAtlasGuiHandleMonitor }

constructor TAtlasGuiHandleMonitor.Create(const AHost: TAtlasGuiHandleHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasGuiHandleMonitor.Critical(const AHandles: TAtlasGuiHandles): Boolean;
var
  mPercent: Integer;
begin
  mPercent := FHost.WarnPercent();
  Result := (mPercent > 0) and (AHandles.WorstPercent >= mPercent);
end;

procedure TAtlasGuiHandleMonitor.Tick;
var
  mHandles: TAtlasGuiHandles;
  mView: TAtlasGuiHandleView;
begin
  mHandles := FHost.Measure();
  if not mHandles.Measured then
  begin
    Exit;
  end;
  if not FStart.Measured then
  begin
    FStart := mHandles;
    FStartedAt := FHost.Now();
  end;
  mView.Critical := Critical(mHandles);
  mView.Text := TAtlasGuiHandlesTexts.Line(mHandles);
  mView.Hover := TAtlasGuiHandlesTexts.Hover(mHandles, FStart, FStartedAt, FHost.Growth());
  mView.Summary := '';
  if mView.Critical then
  begin
    mView.Summary := TAtlasGuiHandlesTexts.Summary(mHandles);
  end;
  FHost.Show(mView);
  if mView.Critical and not FWarned then
  begin
    FWarned := True;
    FHost.Warn(TAtlasGuiHandlesTexts.WarnTitle, TAtlasGuiHandlesTexts.WarnText(mHandles));
  end;
end;

end.
