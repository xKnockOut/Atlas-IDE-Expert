/// <summary>Ablauf von „Gezielt hineinspringen“ (#836) nach der Liste, ohne IDE prüfbar (#1967).</summary>
/// <remarks>
/// Was nach der Antwort des Servers geschieht, welche Taste die Liste bedient, welche Haltepunkte der Sprung braucht
/// und was ein Halt danach bedeutet. Atlas.IDE.Debugger.Debug.Hosting.StepInto fragt Debugger, Server und Tastatur.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Internals.StepIntoJump;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepInto;

type
  TAtlasStepIntoJump = class
  public const
    // Tasten wie in Winapi.Windows (VK_*), hier ohne Windows.
    cKeyReturn = $0D;
    cKeyEscape = $1B;
    cKeyUp = $26;
    cKeyDown = $28;
    cKeyNumpad0 = $60;
    cKeyNumpad1 = $61;
    cKeyNumpad9 = $69;
  public
    /// <summary>Was nach der Antwort geschieht: nichts anbieten, gleich springen oder die Liste zeigen.</summary>
    class function Offer(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer; static;
    /// <summary>Taste AKey (virtueller Code) in der Liste; bei Digit die Ziffer 1 bis 9 in ADigit.</summary>
    class function KeyOf(AKey: Word; out ADigit: Integer): TAtlasStepKey; static;
    /// <summary>Gewählte Zeile AIndex lässt sich anspringen.</summary>
    class function CanAccept(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean; static;
    /// <summary>Wert von DCC_DebugDCUs: Haltepunkte in RTL, VCL und FMX greifen.</summary>
    class function DebugDcus(const AValue: string): Boolean; static;
    /// <summary>Zweiter Haltepunkt auf der Folgeanweisung von AFileName nötig: Es gibt sie, und sie ist nicht
    /// selbst das Ziel.</summary>
    class function NeedsFollowBreak(const AJump: TAtlasStepJump; const AFileName: string): Boolean; static;
    /// <summary>Halt an AFileName/ALine; AStartFile: Datei der Liste, AStopped: gewöhnlicher Halt (nicht
    /// Exception).</summary>
    class function Arrival(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer;
      const AStartFile: string; AStopped: Boolean): TAtlasStepArrival; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.StepInto;

function SamePlace(const AFileName: string; ALine: Integer; const AOtherFile: string; AOtherLine: Integer): Boolean;
begin
  Result := TPathKeys.Same(AFileName, AOtherFile) and (ALine = AOtherLine);
end;

{ TAtlasStepIntoJump }

class function TAtlasStepIntoJump.NeedsFollowBreak(const AJump: TAtlasStepJump; const AFileName: string): Boolean;
begin
  Result := (AJump.FollowLine >= 0) and
    not SamePlace(AJump.Target.FileName, AJump.Target.Line, AFileName, AJump.FollowLine);
end;

class function TAtlasStepIntoJump.Arrival(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer;
  const AStartFile: string; AStopped: Boolean): TAtlasStepArrival;
begin
  if not AJump.SeenRunning and (AJump.Stop = AJump.StartStop) and
    SamePlace(AFileName, ALine, AJump.StartFile, AJump.StartLine) then
  begin
    Result := TAtlasStepArrival.NotYet;
  end
  else if SamePlace(AFileName, ALine, AJump.Target.FileName, AJump.Target.Line) then
  begin
    Result := TAtlasStepArrival.AtTarget;
  end
  else if SamePlace(AFileName, ALine, AStartFile, AJump.FollowLine) then
  begin
    Result := TAtlasStepArrival.NotCalled;
  end
  else if AStopped then
  begin
    Result := TAtlasStepArrival.Elsewhere;
  end
  else
  begin
    Result := TAtlasStepArrival.Other;
  end;
end;

class function TAtlasStepIntoJump.Offer(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer;
begin
  if TAtlasStepInto.ActsLikeStepInto(ARows) then
  begin
    Result := TAtlasStepOffer.StepInto;
  end
  else if TAtlasStepInto.NextAvailable(ARows, 0, 1) < 0 then
  begin
    Result := TAtlasStepOffer.Nothing;
  end
  else
  begin
    Result := TAtlasStepOffer.List;
  end;
end;

class function TAtlasStepIntoJump.KeyOf(AKey: Word; out ADigit: Integer): TAtlasStepKey;
begin
  ADigit := 0;
  case AKey of
    cKeyReturn:
      Result := TAtlasStepKey.Accept;
    cKeyEscape:
      Result := TAtlasStepKey.Cancel;
    cKeyUp:
      Result := TAtlasStepKey.Up;
    cKeyDown:
      Result := TAtlasStepKey.Down;
    Ord('1')..Ord('9'):
      begin
        ADigit := AKey - Ord('0');
        Result := TAtlasStepKey.Digit;
      end;
    cKeyNumpad1..cKeyNumpad9:
      begin
        ADigit := AKey - cKeyNumpad0;
        Result := TAtlasStepKey.Digit;
      end;
  else
    Result := TAtlasStepKey.None;
  end;
end;

class function TAtlasStepIntoJump.CanAccept(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(ARows)) and ARows[AIndex].Available;
end;

class function TAtlasStepIntoJump.DebugDcus(const AValue: string): Boolean;
begin
  Result := SameText(Trim(AValue), 'true');
end;

end.
