/// <summary>Verbindet den Reiter „Stabilität“ in „Atlas-Diagnose“ mit dem Stabilitätsbuch (#4016).</summary>
/// <remarks>
/// Teil des Diagnosemodus (TAtlasIdeDiagnosticMode): Liest und leert das Buch über die Zugänge der Shell. Beides läuft
/// im Thread des Schreibers; die Antwort kommt über TAtlasMainThread zurück und füllt die Seite, falls das Fenster dann
/// noch besteht. Weil das Fenster den Diagnosemodus überleben kann, nimmt der Destruktor der Seite ihre Rückrufe.
/// Ein Doppelklick auf einen Hänger sucht ihn unter den Hängern der laufenden Messung.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.StabilityTab;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Text.Stability.Contract,
  Atlas.IDE.Base.Core.Diagnostics.Stability,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

type
  /// <summary>Zugang zum Stabilitätsbuch; setzt die Shell. Nicht Zugewiesenes tut nichts.</summary>
  TAtlasStabilityAccess = record
    /// <summary>Liest das Buch im Hintergrund.</summary>
    Read: TProc<TAtlasStabilityAnswer>;
    /// <summary>Leert das Buch im Hintergrund und liefert den Stand danach.</summary>
    Clear: TProc<TAtlasStabilityAnswer>;
    /// <summary>Schreibt Atlas mit (diagnostics.stabilityLog)? Hauptthread; ohne Zuweisung ja.</summary>
    Recording: TFunc<Boolean>;
  end;

  /// <summary>Anbindung des Reiters „Stabilität“; besteht so lange wie der Diagnosemodus.</summary>
  TAtlasStabilityTab = class
  private class var
    /// <summary>Bestehende Anbindung; eine späte Antwort des Schreibers fragt sie, ob es noch ein Ziel gibt.</summary>
    FInstance: TAtlasStabilityTab;
  private
    FAccess: TAtlasStabilityAccess;
    FFrame: TFunc<TAtlasDiagnosticsFrame>;
    /// <summary>Antwort des Schreibers: reicht den Stand in den Hauptthread weiter.</summary>
    class function AnswerHandler: TAtlasStabilityAnswer; static;
    /// <summary>Zeigt AContent im Fenster, falls es besteht.</summary>
    procedure Show(const AContent: TAtlasStabilityContent);
    /// <summary>Ruft AAccess mit der Antwort AnswerHandler, wenn zugewiesen.</summary>
    class procedure Request(const AAccess: TProc<TAtlasStabilityAnswer>); static;
    /// <summary>Zeigt den Hänger AEvent im Reiter „Hänger“ oder sagt, dass er dort nicht mehr steht.</summary>
    procedure ShowHang(const AEvent: TStabilityEvent);
  public
    /// <summary>Reiter mit dem Buch hinter AAccess; AFrame liefert den Rahmen des Fensters oder nil.</summary>
    constructor Create(const AAccess: TAtlasStabilityAccess; const AFrame: TFunc<TAtlasDiagnosticsFrame>);
    /// <summary>Nimmt der Seite ihre Rückrufe, denn das Fenster kann länger bestehen.</summary>
    destructor Destroy; override;
    /// <summary>Verbindet die Seite eines neuen Rahmens.</summary>
    procedure Wire(AFrame: TAtlasDiagnosticsFrame);
    /// <summary>Sagt der Seite, ob Atlas mitschreibt (nach jeder Änderung der Einstellungen).</summary>
    procedure ApplySettings(AFrame: TAtlasDiagnosticsFrame);
    /// <summary>Liest neu, wenn der Reiter gewählt ist (Fenster wieder gezeigt).</summary>
    procedure WindowShown(AFrame: TAtlasDiagnosticsFrame);
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPage;

/// <summary>AText in die Zwischenablage; False, wenn sie gerade gesperrt ist.</summary>
function CopyToClipboard(const AText: string): Boolean;
var
  mText: string;
begin
  mText := AText;
  Result := TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      Clipboard.AsText := mText;
    end);
end;

{ TAtlasStabilityTab }

constructor TAtlasStabilityTab.Create(const AAccess: TAtlasStabilityAccess;
  const AFrame: TFunc<TAtlasDiagnosticsFrame>);
begin
  inherited Create;
  FAccess := AAccess;
  FFrame := AFrame;
  FInstance := Self;
end;

destructor TAtlasStabilityTab.Destroy;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := FFrame();
  if mFrame <> nil then
  begin
    mFrame.Stability.Actions := Default(TAtlasStabilityActions);
  end;
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  inherited;
end;

class function TAtlasStabilityTab.AnswerHandler: TAtlasStabilityAnswer;
begin
  Result :=
    procedure(const AContent: TAtlasStabilityContent)
    var
      mContent: TAtlasStabilityContent;
    begin
      mContent := AContent;
      TAtlasMainThread.Queue(TAtlasFeature.Settings,
        procedure
        begin
          if FInstance <> nil then
          begin
            FInstance.Show(mContent);
          end;
        end);
    end;
end;

procedure TAtlasStabilityTab.Show(const AContent: TAtlasStabilityContent);
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := FFrame();
  if mFrame <> nil then
  begin
    mFrame.Stability.SetContent(AContent);
  end;
end;

class procedure TAtlasStabilityTab.Request(const AAccess: TProc<TAtlasStabilityAnswer>);
var
  mAnswer: TAtlasStabilityAnswer;
begin
  if Assigned(AAccess) then
  begin
    mAnswer := AnswerHandler();
    AAccess(mAnswer);
  end;
end;

procedure TAtlasStabilityTab.ShowHang(const AEvent: TStabilityEvent);
var
  mFrame: TAtlasDiagnosticsFrame;
  mIndex: Integer;
begin
  mFrame := FFrame();
  if mFrame = nil then
  begin
    Exit;
  end;
  mIndex := -1;
  if mFrame.PluginTimings then
  begin
    mIndex := TAtlasStabilityView.HangIndex(TAtlasPluginRows.Hangs(TAtlasPluginTimings.Shared.Snapshot), AEvent,
      mFrame.Stability.Model.Content.UtcOffset);
  end;
  if mIndex >= 0 then
  begin
    mFrame.SelectPage(TAtlasDiagnosticPage.Hangs);
    mFrame.Hangs.Grid.RevealRow(mIndex);
  end
  else
  begin
    mFrame.Stability.ShowNotice(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityHangGone));
  end;
end;

procedure TAtlasStabilityTab.Wire(AFrame: TAtlasDiagnosticsFrame);
var
  mActions: TAtlasStabilityActions;
begin
  mActions.Reload :=
    procedure
    begin
      Request(FAccess.Read);
    end;
  mActions.Clear :=
    procedure
    begin
      Request(FAccess.Clear);
    end;
  mActions.CopyText :=
    function(AText: string): Boolean
    begin
      Result := CopyToClipboard(AText);
    end;
  mActions.ShowHang :=
    procedure(AEvent: TStabilityEvent)
    begin
      ShowHang(AEvent);
    end;
  AFrame.Stability.Actions := mActions;
  ApplySettings(AFrame);
  WindowShown(AFrame);
end;

procedure TAtlasStabilityTab.ApplySettings(AFrame: TAtlasDiagnosticsFrame);
begin
  if AFrame <> nil then
  begin
    AFrame.Stability.SetRecording(not Assigned(FAccess.Recording) or FAccess.Recording());
  end;
end;

procedure TAtlasStabilityTab.WindowShown(AFrame: TAtlasDiagnosticsFrame);
begin
  if (AFrame <> nil) and (AFrame.ActivePage = TAtlasDiagnosticPage.Stability) then
  begin
    Request(FAccess.Read);
  end;
end;

end.
