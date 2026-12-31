/// <summary>Nachholen der Klammer- und Blockpaare, wenn ein Lauf beim Zeichnen nicht zur Analyse passt.</summary>
/// <remarks>
/// Nachholen der Klammer- und Blockpaare (#514) ohne VCL und Open Tools API (das Neuzeichnen reicht der
/// Aufrufer): Passt ein Textlauf oder eine Zeile beim Zeichnen nicht zur Analyse, lässt Atlas sie ungefärbt (sonst
/// landeten Paarfarben in fremden Zeilen). Das geschieht, wenn die IDE Zeilen zeichnet, bevor die Analyse den neuen
/// Text kennt oder während sie Zeilennummern noch verschoben meldet, etwa direkt nach dem Einfügen mehrerer Zeilen
/// über einen Schreiber (/helper). Ohne weiteres Neuzeichnen blieben diese Zeilen bis zum nächsten Bildlauf
/// ungefärbt. Deshalb wird nach einer solchen Abweichung der Editor einmal neu gezeichnet, höchstens einmal je Stand
/// der Analyse, damit eine Zeile, die nie passt, keine Schleife auslöst. Eingereiht wird über TAtlasMainThread, nach
/// dem laufenden Zeichnen; das Zeichnen bleibt in Atlas.IDE.Editor.Structure.Hosting.Pairs.</remarks>
unit Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp;

interface

uses
  System.Classes;

type
  /// <summary>Default(TAtlasPairsCatchUp): für den aktuellen Stand noch nicht neu gezeichnet.</summary>
  TAtlasPairsCatchUp = record
  private
    FRepainted: Boolean;
  public
    /// <summary>Die Analyse hat einen neuen Text gelesen.</summary>
    procedure Analyzed;
    /// <summary>Ein Lauf oder eine Zeile passte nicht zur Analyse: True, wenn für diesen Stand noch nicht neu
    /// gezeichnet wurde (der Aufrufer lässt den Editor dann neu zeichnen).</summary>
    function RepaintAfterMismatch: Boolean;
    /// <summary>Wie RepaintAfterMismatch; bei True ARepaint nach dem laufenden Zeichnen einreihen (höchstens ein
    /// Eintrag wartet). ARepaint fängt kein Objekt ein, damit nach dem Abbau nichts mehr erreicht wird.</summary>
    procedure Mismatched(const ARepaint: TThreadProcedure);
    /// <summary>Beim Start der Klammerpaare: Ein Neuzeichnen, das noch wartete, als das Modul abgemeldet wurde, ist
    /// verworfen und meldet sich nicht mehr zurück (#3926).</summary>
    class procedure Reset; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

var
  /// <summary>Ein nachgeholtes Neuzeichnen steht schon in der Warteschlange.</summary>
  GPending: Boolean;

class procedure TAtlasPairsCatchUp.Reset;
begin
  GPending := False;
end;

procedure TAtlasPairsCatchUp.Analyzed;
begin
  FRepainted := False;
end;

function TAtlasPairsCatchUp.RepaintAfterMismatch: Boolean;
begin
  Result := not FRepainted;
  FRepainted := True;
end;

procedure TAtlasPairsCatchUp.Mismatched(const ARepaint: TThreadProcedure);
begin
  if not RepaintAfterMismatch or GPending then
  begin
    Exit;
  end;
  GPending := True;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Pairs,
    procedure
    begin
      GPending := False;
      ARepaint;
    end);
end;

end.
