/// <summary>Urteil der Hänger-Sicherung über einen gezählten Hänger: Funktion, Folge, Hänger im Zeitfenster und Takt.
/// </summary>
/// <remarks>
/// Gemeinsame Daten der Hänger-Sicherung (#4009): Die Sicherung füllt das Urteil, Texte und Benachrichtigung lesen es.
/// Hier stehen auch die beiden festen Grenzen, die beide Seiten brauchen. Ohne VCL und Windows.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.HangVerdict;

interface

uses
  Atlas.Plugin.Diagnostics.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Folge eines gezählten Hängers: nur gezählt, gebremst, abgeschaltet.</summary>
  TAtlasHangStage = (Counted, Braked, SwitchedOff);
{$SCOPEDENUMS OFF}

  /// <summary>Urteil der Sicherung über einen gezählten Hänger.</summary>
  TAtlasHangVerdict = record
  public const
    /// <summary>Beim so vielten Hänger wird abgeschaltet.</summary>
    cLimit = 3;
    /// <summary>Zeitfenster der Zählung in Minuten.</summary>
    cWindowMinutes = 10;
  public
    Feature: TAtlasFeature;
    Stage: TAtlasHangStage;
    /// <summary>Der Hänger gehört zu einem Befehl des Benutzers: nur gezählt, ohne Folge.</summary>
    Command: Boolean;
    /// <summary>Dauer der Hänger im Zeitfenster in ms, ältester zuerst.</summary>
    Durations: TArray<Int64>;
    /// <summary>Zeitpunkt des letzten Hängers.</summary>
    At: TDateTime;
    /// <summary>Normaler Takt in ms; 0 ohne Bremse.</summary>
    NormalMs: Integer;
    /// <summary>Geltender, verlängerter Takt in ms; 0 ohne Bremse.</summary>
    SlowMs: Integer;
    /// <summary>Berichte des Wächters zu diesen Hängern (Zwischenablage).</summary>
    Stacks: string;
    /// <summary>Zahl der Hänger im Zeitfenster.</summary>
    function Count: Integer;
  end;

  /// <summary>Nimmt ein Urteil an (Benachrichtigung, Stabilitätsbuch).</summary>
  TAtlasHangVerdictProc = reference to procedure(const AVerdict: TAtlasHangVerdict);

implementation

{ TAtlasHangVerdict }

function TAtlasHangVerdict.Count: Integer;
begin
  Result := Length(Durations);
end;

end.
