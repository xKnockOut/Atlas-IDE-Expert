/// <summary>Längster Hänger während eines Szenarios, gemessen am Takt des Ablaufs (Prüfpunkt hang.max).</summary>
/// <remarks>
/// Steht der Hauptthread, kommt auch der Zeitgeber des Selbsttests nicht: Der Abstand zwischen zwei Takten zeigt, wie
/// lange. Anders als der Einfrier-Wächter braucht das keine Schwelle und läuft auch, wenn er abgeschaltet ist
/// (#4013). Der Takt selbst (etwa 100 ms) zählt mit. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest;

type
  TAtlasScenarioHangMeter = record
  public const
    /// <summary>Kennung des Prüfpunkts; der Ablauf beantwortet ihn selbst.</summary>
    cProbe = 'hang.max';
  private
    FLastMs: Int64;
    FMaxMs: Int64;
  public
    /// <summary>Beginnt neu bei ANowMs; frühere Abstände zählen nicht mehr.</summary>
    procedure Start(ANowMs: Int64);
    /// <summary>Ein Takt zur Zeit ANowMs.</summary>
    procedure Beat(ANowMs: Int64);
    /// <summary>Der längste Abstand seit Start in Millisekunden, der laufende (bis ANowMs) eingeschlossen; immer
    /// bereit.</summary>
    function Value(ANowMs: Int64): TAtlasSelfTestValue;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

{ TAtlasScenarioHangMeter }

procedure TAtlasScenarioHangMeter.Start(ANowMs: Int64);
begin
  FLastMs := ANowMs;
  FMaxMs := 0;
end;

procedure TAtlasScenarioHangMeter.Beat(ANowMs: Int64);
begin
  FMaxMs := Max(FMaxMs, ANowMs - FLastMs);
  FLastMs := ANowMs;
end;

function TAtlasScenarioHangMeter.Value(ANowMs: Int64): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.Text := IntToStr(Max(FMaxMs, ANowMs - FLastMs));
end;

end.
