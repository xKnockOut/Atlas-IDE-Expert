/// <summary>Zurück- und Vor-Taste der Maus in Code-Editor, Formular-Designer und den übrigen Fenstern der
/// IDE.</summary>
/// <remarks>
/// Zurück- und Vor-Taste der Maus (#1889) im Code-Editor, im Formular-Designer
/// und in den übrigen Fenstern der IDE:
/// - Ein TApplicationEvents liest die Nachrichtenschleife der IDE; nur
///   Nachrichten an Fenster des eigenen Prozesses kommen dort an.
/// - Zuerst die Atlas-Fenster mit eigenem Verlauf (TAtlasMouseHistory, etwa die
///   Issue-Vorschau), sonst der Navigationsverlauf (#504) wie Alt+←/Alt+→.
/// - Verbraucht wird die Nachricht nur, wenn Atlas sie übernommen hat; am
///   Anfang bzw. Ende des Verlaufs geht sie unverändert weiter (kein Ton).
/// - Mit navigation.mouseButtons oder navHistory.enabled aus: keine Wirkung.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.MouseButtons;

interface

type
  /// <summary>Atlas-Fenster mit eigenem Verlauf (die Shell reicht TAtlasMouseHistory.Route herein): True, wenn
  /// AWindow den Schritt übernommen hat.</summary>
  TAtlasMouseRoute = reference to function(AWindow: THandle; AForward: Boolean): Boolean;

  TAtlasIdeMouseButtons = class
  private class var
    FEvents: TObject;
    FRoute: TAtlasMouseRoute;
  public
    /// <summary>Liest die Maustasten in der Nachrichtenschleife der IDE und leitet sie über ARoute weiter.</summary>
    class procedure Install(const ARoute: TAtlasMouseRoute); static;
    /// <summary>Hört auf, die Maustasten zu lesen.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.AppEvnts,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.MouseButtons,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.NavHistory;

type
  TMouseEvents = class(TComponent)
  private
    FEvents: TApplicationEvents;
    procedure Message(var AMsg: TMsg; var AHandled: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
  end;

{ TMouseEvents }

constructor TMouseEvents.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FEvents := TApplicationEvents.Create(Self);
  FEvents.OnMessage := Message;
end;

procedure TMouseEvents.Message(var AMsg: TMsg; var AHandled: Boolean);
var
  mDirection: TAtlasNavDirection;
  mWindow: HWND;
  mTaken: Boolean;
begin
  if AHandled or not TAtlasSettings.Current.MouseNavButtons then
  begin
    Exit;
  end;
  mDirection := TAtlasMouseButtons.DirectionOf(AMsg.message, AMsg.wParam, AMsg.lParam);
  if mDirection = TAtlasNavDirection.None then
  begin
    Exit;
  end;
  mWindow := AMsg.hwnd;
  mTaken := False;
  TAtlasGuard.Run(TAtlasFeature.NavHistory,
    procedure
    begin
      mTaken := (Assigned(TAtlasIdeMouseButtons.FRoute) and
        TAtlasIdeMouseButtons.FRoute(mWindow, mDirection = TAtlasNavDirection.Forward)) or
        TAtlasIdeNavHistory.Step(mDirection = TAtlasNavDirection.Forward);
    end);
  AHandled := mTaken;
end;

{ TAtlasIdeMouseButtons }

class procedure TAtlasIdeMouseButtons.Install(const ARoute: TAtlasMouseRoute);
begin
  FreeAndNil(FEvents);
  FRoute := ARoute;
  FEvents := TMouseEvents.Create(nil);
end;

class procedure TAtlasIdeMouseButtons.Uninstall;
begin
  FreeAndNil(FEvents);
  FRoute := nil;
end;

end.
