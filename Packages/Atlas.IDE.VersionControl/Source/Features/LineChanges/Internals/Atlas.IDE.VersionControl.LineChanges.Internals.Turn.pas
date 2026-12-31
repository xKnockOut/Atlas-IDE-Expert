/// <summary>Abschnitt eines Stands der Änderungsmarken: gilt, bis der Stand ihn beendet.</summary>
/// <remarks>
/// Hintergrundarbeit und eingereihte Aufrufe halten den Abschnitt fest, nicht den Stand: Ist der Stand frei oder für
/// eine andere Datei da, sagt Valid nein. Expire und Valid nur im Hauptthread; freigeben darf ihn jeder Thread.
/// </remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Turn;

interface

uses
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Abschnitt, den sein Besitzer beenden kann.</summary>
  IAtlasEndingTurn = interface(IAtlasLineTurn)
    ['{A95D3E07-41C8-4B6F-B2E4-8D0F67C13A5B}']
    /// <summary>Beendet den Abschnitt.</summary>
    procedure Expire;
  end;

  /// <summary>Abschnitt; gilt ab dem Anlegen.</summary>
  TAtlasLineTurn = class(TInterfacedObject, IAtlasLineTurn, IAtlasEndingTurn)
  private
    FExpired: Boolean;
  public
    /// <inheritdoc/>
    function Valid: Boolean;
    /// <inheritdoc/>
    procedure Expire;
  end;

implementation

{ TAtlasLineTurn }

function TAtlasLineTurn.Valid: Boolean;
begin
  Result := not FExpired;
end;

procedure TAtlasLineTurn.Expire;
begin
  FExpired := True;
end;

end.
