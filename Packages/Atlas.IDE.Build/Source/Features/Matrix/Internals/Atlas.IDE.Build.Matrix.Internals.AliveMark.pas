/// <summary>Lebensmarke des Ablaufs „Alle Kombinationen bauen“ (#553).</summary>
/// <remarks>Ablauf und Rückrufe teilen sich eine Marke: Der Ablauf löscht sie beim Freigeben, eine späte Antwort eines
/// Builds sieht das und tut nichts mehr.</remarks>
unit Atlas.IDE.Build.Matrix.Internals.AliveMark;

interface

type
  /// <summary>Lebt der Ablauf noch? Rückrufe halten die Marke, nicht den Ablauf.</summary>
  TAtlasMatrixAliveMark = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Legt die Lebensmarke lebend an.</summary>
    constructor Create;
    /// <summary>False, sobald der Ablauf freigegeben ist.</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

implementation

{ TAtlasMatrixAliveMark }

constructor TAtlasMatrixAliveMark.Create;
begin
  inherited Create;
  FAlive := True;
end;

end.
