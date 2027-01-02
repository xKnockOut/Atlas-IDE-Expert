/// <summary>Anteil der Atlas-Funktionen an einem Hänger des Hauptthreads (#4009).</summary>
/// <remarks>
/// Der Einfrier-Wächter fragt während eines Hängers alle paar Millisekunden, welche Funktion läuft
/// (TAtlasRunningFeature.Current), und nennt am Ende die mit der längsten Zeit. Eine einzige Frage in dem Augenblick,
/// in dem die Schwelle überschritten ist, träfe die Falsche: Lädt die IDE acht Sekunden ein Projekt und läuft dabei
/// gerade für Millisekunden eine Funktion, trüge diese die acht Sekunden; begänne eine erst nach der Schwelle,
/// fiele sie nie auf. Ohne Windows und Open Tools API, ohne Speicher anzufordern.</remarks>
unit Atlas.Plugin.Diagnostics.HangShare;

interface

uses
  Atlas.Plugin.Diagnostics.Contract;

type
  /// <summary>Zeit je Funktion während eines Hängers; die Uhr ist die des Aufrufers in Millisekunden.</summary>
  TAtlasHangShare = record
  private
    FMs: array[TAtlasFeature] of Int64;
    /// <summary>Davon in einem Befehl des Benutzers.</summary>
    FCommandMs: array[TAtlasFeature] of Int64;
    FLastAt: Int64;
    /// <summary>Lief beim letzten Blick eine Funktion?</summary>
    FRuns: Boolean;
    /// <summary>Diese Funktion; nur mit FRuns.</summary>
    FFeature: TAtlasFeature;
    /// <summary>Lief sie in einem Befehl des Benutzers?</summary>
    FCommand: Boolean;
  public
    /// <summary>Hänger, der bei AAt begann.</summary>
    class function StartedAt(AAt: Int64): TAtlasHangShare; static;
    /// <summary>Blick um AAt: Läuft eine Funktion (ARuns), gehört ihr die Zeit seit dem letzten Blick; ACommand: Sie
    /// läuft in einem Befehl des Benutzers.</summary>
    procedure Look(ARuns: Boolean; AFeature: TAtlasFeature; ACommand: Boolean; AAt: Int64);
    /// <summary>Funktion mit der längsten Zeit und diese Zeit; False, wenn keine lief. Der Hänger endet bei AAt, die
    /// Zeit seit dem letzten Blick gehört der Funktion, die dabei lief.</summary>
    function Largest(AAt: Int64; out AFeature: TAtlasFeature; out AMs: Int64): Boolean;
    /// <summary>Lief AFeature während des Hängers überwiegend in einem Befehl des Benutzers? Nach Largest.</summary>
    function MostlyCommand(AFeature: TAtlasFeature): Boolean;
  end;

implementation

{ TAtlasHangShare }

class function TAtlasHangShare.StartedAt(AAt: Int64): TAtlasHangShare;
begin
  Result := Default(TAtlasHangShare);
  Result.FLastAt := AAt;
end;

procedure TAtlasHangShare.Look(ARuns: Boolean; AFeature: TAtlasFeature; ACommand: Boolean; AAt: Int64);
begin
  FRuns := ARuns;
  FCommand := ACommand;
  if ARuns then
  begin
    FFeature := AFeature;
    Inc(FMs[AFeature], AAt - FLastAt);
    if ACommand then
    begin
      Inc(FCommandMs[AFeature], AAt - FLastAt);
    end;
  end;
  FLastAt := AAt;
end;

function TAtlasHangShare.Largest(AAt: Int64; out AFeature: TAtlasFeature; out AMs: Int64): Boolean;
var
  mFeature: TAtlasFeature;
begin
  Look(FRuns, FFeature, FCommand, AAt);
  AFeature := Low(TAtlasFeature);
  AMs := 0;
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    if FMs[mFeature] > AMs then
    begin
      AFeature := mFeature;
      AMs := FMs[mFeature];
    end;
  end;
  Result := AMs > 0;
end;

function TAtlasHangShare.MostlyCommand(AFeature: TAtlasFeature): Boolean;
begin
  Result := FCommandMs[AFeature] > FMs[AFeature] div 2;
end;

end.
