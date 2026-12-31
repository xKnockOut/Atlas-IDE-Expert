/// <summary>Andockbares Fenster „Atlas-Prüfung“ in der IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Prüfung“ (#909): verankerbar wie das
/// Lesezeichen-Fenster (#622) über TAtlasFrameDock, Inhalt TAtlasProblemsFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// Die IDE speichert Lage und Andockung im Desktop; dabei meldet AOnSave
/// (Prepare), damit die Spalten in problems.window.columns landen. AOnFrame
/// meldet einen neuen Frame, damit TAtlasIdeProblems ihn verdrahtet und füllt.
/// F1 (#1886): mit gewähltem Atlas-Befund die Seite seiner Regel, sonst die Seite des Fensters.</remarks>
unit Atlas.ToolsApi.Problems.Window;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Vcl.Problems.Frame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock;

type
  TAtlasIdeProblemsWindow = class
  private class var
    /// <summary>Fenster ab Prepare, sonst nil.</summary>
    FDock: TAtlasFrameDock;
  public
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879); nichts, wenn es schon angemeldet ist. AOnFrame: ein neuer Frame ist entstanden, AOnSave: die IDE
    /// speichert den Desktop.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasProblemsFrame>; const AOnSave: TProc); static;
    /// <summary>Meldet das Fenster ab und gibt es frei, falls die IDE es nicht schon zerstört hat.</summary>
    class procedure Release; static;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil vor Prepare oder wenn die IDE keine andockbaren Fenster
    /// anbietet.</summary>
    class function Show: TAtlasProblemsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasProblemsFrame; static;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, falls angelegt.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt die Farben des IDE-Themas in den Inhalt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Regel des ersten markierten Atlas-Befunds (#1886); False ohne Fenster oder ohne solchen Befund
    /// (Compilermeldungen haben keine Regelseite). Die Shell meldet sie als F1 des Fensters an.</summary>
    class function SelectedRule(out ARule: string): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Findings;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasProblems';

{ TAtlasIdeProblemsWindow }

class procedure TAtlasIdeProblemsWindow.Prepare(const AOnFrame: TProc<TAtlasProblemsFrame>; const AOnSave: TProc);
begin
  if FDock <> nil then
  begin
    Exit;
  end;
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasStrings.Text(TAtlasTextId.ProblemsWindowCaption);
    end,
    TAtlasProblemsFrame,
    procedure(AFrame: TCustomFrame)
    begin
      AOnFrame(AFrame as TAtlasProblemsFrame);
    end,
    AOnSave);
end;

class procedure TAtlasIdeProblemsWindow.Release;
begin
  FreeAndNil(FDock);
end;

class function TAtlasIdeProblemsWindow.Show: TAtlasProblemsFrame;
begin
  if FDock <> nil then
  begin
    FDock.Show;
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeProblemsWindow.ExistingFrame: TAtlasProblemsFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasProblemsFrame) then
  begin
    Result := TAtlasProblemsFrame(FDock.Frame);
  end;
end;

class function TAtlasIdeProblemsWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

class procedure TAtlasIdeProblemsWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

class procedure TAtlasIdeProblemsWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

class procedure TAtlasIdeProblemsWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

class function TAtlasIdeProblemsWindow.SelectedRule(out ARule: string): Boolean;
var
  mFrame: TAtlasProblemsFrame;
  mFinding: TAtlasFinding;
begin
  Result := False;
  ARule := '';
  mFrame := ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  for mFinding in mFrame.SelectedFindings do
  begin
    if (mFinding.Problem.Source <> TAtlasProblem.cCompilerSource) and (mFinding.Rule <> '') then
    begin
      ARule := mFinding.Rule;
      Exit(True);
    end;
  end;
end;

end.
