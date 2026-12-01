unit Atlas.IDE.Tracker.Issues.Views;

// Fenster des Trackers für die Steuerung (#3093): Die Shell legt sie in Hosting an und setzt sie beim Anmelden
// über Use, beim Abmelden leert sie sie wieder. Ohne Fenster (Tests, Server) liefern die Abfragen nil.

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Flow;

type
  /// <summary>Fenster des Trackers; nil = keins.</summary>
  TAtlasTrackerWindows = record
    Board: IAtlasBoardWindow;
    Flow: IAtlasFlowWindow;
  end;

  TAtlasTrackerViews = class
  private class var
    FWindows: TAtlasTrackerWindows;
  public
    /// <summary>Fenster setzen (Shell beim Anmelden) bzw. mit Default(TAtlasTrackerWindows) leeren.</summary>
    class procedure Use(const AWindows: TAtlasTrackerWindows); static;
    /// <summary>Fenster „Atlas-Board“; nil ohne.</summary>
    class function Board: IAtlasBoardWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Board“, falls es existiert; nil ohne Fenster.</summary>
    class function BoardView: IAtlasBoardView; static;
    /// <summary>Fenster „Atlas-Ablauf“; nil ohne.</summary>
    class function Flow: IAtlasFlowWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Ablauf“, falls es existiert; nil ohne Fenster.</summary>
    class function FlowView: IAtlasFlowView; static;
  end;

implementation

{ TAtlasTrackerViews }

class procedure TAtlasTrackerViews.Use(const AWindows: TAtlasTrackerWindows);
begin
  FWindows := AWindows;
end;

class function TAtlasTrackerViews.Board: IAtlasBoardWindow;
begin
  Result := FWindows.Board;
end;

class function TAtlasTrackerViews.BoardView: IAtlasBoardView;
begin
  Result := nil;
  if FWindows.Board <> nil then
  begin
    Result := FWindows.Board.View;
  end;
end;

class function TAtlasTrackerViews.Flow: IAtlasFlowWindow;
begin
  Result := FWindows.Flow;
end;

class function TAtlasTrackerViews.FlowView: IAtlasFlowView;
begin
  Result := nil;
  if FWindows.Flow <> nil then
  begin
    Result := FWindows.Flow.View;
  end;
end;

end.
