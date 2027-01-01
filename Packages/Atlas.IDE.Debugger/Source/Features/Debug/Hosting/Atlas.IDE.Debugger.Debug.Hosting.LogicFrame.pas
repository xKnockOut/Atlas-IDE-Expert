/// <summary>Gemeinsame Basis der Frames des Debuggers, die erst nach dem Anlegen ihre Dienste bekommen.</summary>
/// <remarks>Die IDE legt den Frame eines andockbaren Fensters selbst an, auch schon mit dem Desktop. Das Fenster setzt
/// Debug danach; bis dahin ist es nil, und der Frame zeigt nichts.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogicFrame;

interface

uses
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  /// <summary>Frame mit den Diensten des Debuggers.</summary>
  TAtlasDebugLogicFrame = class(TFrame)
  private
    FDebug: TAtlasDebugLogic;
    /// <summary>Merkt AValue und ruft DebugChanged.</summary>
    procedure SetDebug(AValue: TAtlasDebugLogic);
  protected
    /// <summary>Die Dienste sind gesetzt: an Teile weitergeben und füllen, was ohne sie leer blieb.</summary>
    procedure DebugChanged; virtual; abstract;
  public
    /// <summary>Dienste des Debuggers; das Fenster setzt sie, sobald die IDE den Frame angelegt hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write SetDebug;
  end;

implementation

{ TAtlasDebugLogicFrame }

procedure TAtlasDebugLogicFrame.SetDebug(AValue: TAtlasDebugLogic);
begin
  FDebug := AValue;
  DebugChanged;
end;

end.
