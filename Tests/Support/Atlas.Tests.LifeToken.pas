/// <summary>Merker für Tests zum Besitz: meldet, wann der letzte Verweis auf ihn fällt.</summary>
unit Atlas.Tests.LifeToken;

interface

uses
  System.SysUtils;

type
  /// <summary>Zählt sich in einem Zähler des Tests mit, solange ihn jemand hält.</summary>
  TLifeToken = class(TInterfacedObject)
  private
    FAlive: PInteger;
  public
    /// <summary>Zählt AAlive^ hoch und beim Freigeben herunter.</summary>
    constructor Create(AAlive: PInteger);
    destructor Destroy; override;
    /// <summary>Neuer Merker als Interface; der Aufrufer hält den ersten Verweis.</summary>
    class function New(AAlive: PInteger): IInterface; static;
    /// <summary>Prüft an einem Fenster oder Dienst: AAttach meldet einen Empfänger an, der einen Merker zu AAlive hält,
    /// ADetach löst ihn; danach geht das Anmelden wieder.</summary>
    class procedure CheckDetach(AAlive: PInteger; const AAttach, ADetach: TProc); static;
  end;

implementation

uses
  DUnitX.TestFramework;

constructor TLifeToken.Create(AAlive: PInteger);
begin
  inherited Create;
  FAlive := AAlive;
  Inc(FAlive^);
end;

destructor TLifeToken.Destroy;
begin
  Dec(FAlive^);
  inherited Destroy;
end;

class function TLifeToken.New(AAlive: PInteger): IInterface;
begin
  Result := TLifeToken.Create(AAlive);
end;

class procedure TLifeToken.CheckDetach(AAlive: PInteger; const AAttach, ADetach: TProc);
begin
  AAttach();
  Assert.AreEqual(1, AAlive^, 'angemeldet');
  ADetach();
  Assert.AreEqual(0, AAlive^, 'gelöst');
  AAttach();
  Assert.AreEqual(1, AAlive^, 'neu angemeldet');
end;

end.
