/// <summary>Tasten der Listen in den Dialogen des Moduls Tests: Die Eingabetaste wählt die Zeile wie ein
/// Doppelklick.</summary>
/// <remarks>
/// Tasten der Listen in den Dialogen des Moduls Tests, reine VCL: Die Eingabetaste wählt die Zeile, wie ein
/// Doppelklick (Langsamste Tests, Spuren der Tests).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ListKeys;

interface

uses
  System.SysUtils;

type
  TAtlasTestsListKeys = class
  public
    /// <summary>Eingabetaste in einer Liste: AKey verbrauchen und AChoose aufrufen; andere Tasten bleiben.</summary>
    class procedure ChooseOnReturn(var AKey: Word; const AChoose: TProc); static;
  end;

implementation

uses
  System.UITypes;

{ TAtlasTestsListKeys }

class procedure TAtlasTestsListKeys.ChooseOnReturn(var AKey: Word; const AChoose: TProc);
begin
  if AKey = vkReturn then
  begin
    AKey := 0;
    AChoose;
  end;
end;

end.
