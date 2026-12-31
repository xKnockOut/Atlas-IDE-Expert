/// <summary>Merker, ob der Besitzer eines eingereihten Aufrufs noch lebt.</summary>
unit Atlas.IDE.Editor.Completion.Internals.Alive;

interface

type
  /// <summary>Lebt, solange eine Senke oder ein eingereihter Aufruf ihn hält; der Besitzer setzt Alive beim Freigeben
  /// auf False.</summary>
  TAtlasAliveToken = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Merker eines lebenden Besitzers.</summary>
    constructor Create;
    /// <summary>Lebt der Besitzer noch?</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

implementation

{ TAtlasAliveToken }

constructor TAtlasAliveToken.Create;
begin
  inherited Create;
  FAlive := True;
end;

end.
