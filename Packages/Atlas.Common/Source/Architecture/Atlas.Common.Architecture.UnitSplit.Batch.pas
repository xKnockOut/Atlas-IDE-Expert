/// <summary>Teilt alle Units über der Grenze nacheinander auf (#3851, Stufe C).</summary>
/// <remarks>
/// Stapel-Aufteilung (#3851, Stufe C): alle Units über der Grenze nacheinander aufteilen.
///
/// - Candidates wählt die Units über der Grenze, größte zuerst, bei gleicher Größe nach Name.
/// - Run führt je Unit den übergebenen Schritt aus, einen nach dem anderen. Scheitert ein Schritt mit einer
///   Ausnahme, bleibt nur diese Unit unberührt (der Schritt schreibt erst am Ende); die übrigen laufen weiter,
///   ohne Folgefehler. Höchstens ALimit Units je Lauf; der Rest wird gezählt.
/// - Markdown berichtet jeden Schritt und die Summen.
///
/// Was ein Schritt tut (Vorschlag rechnen, schreiben), legt der Aufrufer fest; die Unit kennt weder Dateien
/// noch Server.</remarks>
unit Atlas.Common.Architecture.UnitSplit.Batch;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Planned: nur berechnet; Applied: geschrieben; NotSplittable: nur eine Gruppe oder abgelehnt;
  /// Failed: Schritt mit Ausnahme beendet, Unit unberührt.</summary>
  TUnitSplitBatchState = (Planned, Applied, NotSplittable, Failed);
{$SCOPEDENUMS OFF}

  TUnitSplitBatchUnit = record
    UnitName: string;
    FileName: string;
    Lines: Integer;
  end;

  TUnitSplitBatchStep = record
    Source: TUnitSplitBatchUnit;
    State: TUnitSplitBatchState;
    /// <summary>Zahl der Gruppen des Vorschlags (0, wenn nicht berechnet).</summary>
    Groups: Integer;
    /// <summary>Bei Failed die Meldung, bei NotSplittable der Grund (sonst leer).</summary>
    Message: string;
  end;

  TUnitSplitBatchStepFunc = reference to function(const AUnit: TUnitSplitBatchUnit): TUnitSplitBatchStep;

  TUnitSplitBatch = class
  public
    /// <summary>Units aus AUnits mit mehr als AMaxLines Zeilen, größte zuerst.</summary>
    class function Candidates(const AUnits: TArray<TUnitSplitBatchUnit>; AMaxLines: Integer)
      : TArray<TUnitSplitBatchUnit>; static;
    /// <summary>Schritte für die ersten ALimit Units aus ACandidates; ARest: so viele blieben übrig.</summary>
    class function Run(const ACandidates: TArray<TUnitSplitBatchUnit>; ALimit: Integer;
      const AStep: TUnitSplitBatchStepFunc; out ARest: Integer): TArray<TUnitSplitBatchStep>; static;
    /// <summary>Bericht: Tabelle Unit, Zeilen, Gruppen, Ergebnis und Summen; ARest als Hinweis auf weitere Units.
    /// </summary>
    class function Markdown(const ASteps: TArray<TUnitSplitBatchStep>; AMaxLines, ARest: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TBatchText = (Head, TableHead, Planned, Applied, NotSplittable, Failed, Totals, Rest, Empty);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBatchText] of TAtlasText = (
    (De: 'Units über %d Codezeilen: %d bearbeitet'; En: 'Units over %d code lines: %d processed'),
    (De: '| Unit | Codezeilen | Gruppen | Ergebnis |'; En: '| Unit | Code lines | Groups | Result |'),
    (De: 'geplant'; En: 'planned'),
    (De: 'geteilt'; En: 'split'),
    (De: 'nicht teilbar'; En: 'not splittable'),
    (De: 'gescheitert: %s'; En: 'failed: %s'),
    (De: '%d geteilt, %d gescheitert, %d nicht teilbar, %d geplant';
    En: '%d split, %d failed, %d not splittable, %d planned'),
    (De: 'Weitere Units über der Grenze: %d (nächster Lauf).'; En: 'More units over the limit: %d (next run).'),
    (De: 'Keine Unit über %d Codezeilen.'; En: 'No unit over %d code lines.'));

{ TUnitSplitBatch }

class function TUnitSplitBatch.Candidates(const AUnits: TArray<TUnitSplitBatchUnit>; AMaxLines: Integer)
  : TArray<TUnitSplitBatchUnit>;
var
  mList: TList<TUnitSplitBatchUnit>;
  mUnit: TUnitSplitBatchUnit;
begin
  mList := TList<TUnitSplitBatchUnit>.Create;
  try
    for mUnit in AUnits do
    begin
      if mUnit.Lines > AMaxLines then
      begin
        mList.Add(mUnit);
      end;
    end;
    mList.Sort(TComparer<TUnitSplitBatchUnit>.Construct(
      function(const ALeft, ARight: TUnitSplitBatchUnit): Integer
      begin
        Result := ARight.Lines - ALeft.Lines;
        if Result = 0 then
        begin
          Result := CompareStr(ALeft.UnitName, ARight.UnitName);
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TUnitSplitBatch.Run(const ACandidates: TArray<TUnitSplitBatchUnit>; ALimit: Integer;
  const AStep: TUnitSplitBatchStepFunc; out ARest: Integer): TArray<TUnitSplitBatchStep>;
var
  mIndex, mCount: Integer;
begin
  mCount := Length(ACandidates);
  if (ALimit >= 0) and (ALimit < mCount) then
  begin
    mCount := ALimit;
  end;
  ARest := Length(ACandidates) - mCount;
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    try
      Result[mIndex] := AStep(ACandidates[mIndex]);
    except
      on E: Exception do
      begin
        Result[mIndex] := Default(TUnitSplitBatchStep);
        Result[mIndex].Source := ACandidates[mIndex];
        Result[mIndex].State := TUnitSplitBatchState.Failed;
        Result[mIndex].Message := E.Message;
      end;
    end;
  end;
end;

class function TUnitSplitBatch.Markdown(const ASteps: TArray<TUnitSplitBatchStep>; AMaxLines, ARest: Integer): string;
var
  mLines: TStringList;
  mStep: TUnitSplitBatchStep;
  mResult, mGroups: string;
  mCounts: array[TUnitSplitBatchState] of Integer;
  mState: TUnitSplitBatchState;
begin
  for mState := Low(TUnitSplitBatchState) to High(TUnitSplitBatchState) do
  begin
    mCounts[mState] := 0;
  end;
  mLines := TStringList.Create;
  try
    if (Length(ASteps) = 0) and (ARest = 0) then
    begin
      Exit(cTexts[TBatchText.Empty].Fmt([AMaxLines]));
    end;
    mLines.Add(cTexts[TBatchText.Head].Fmt([AMaxLines, Length(ASteps)]));
    mLines.Add('');
    mLines.Add(cTexts[TBatchText.TableHead].Text);
    mLines.Add('| --- | --- | --- | --- |');
    for mStep in ASteps do
    begin
      Inc(mCounts[mStep.State]);
      case mStep.State of
        TUnitSplitBatchState.Planned:
          mResult := cTexts[TBatchText.Planned].Text;
        TUnitSplitBatchState.Applied:
          mResult := cTexts[TBatchText.Applied].Text;
        TUnitSplitBatchState.NotSplittable:
          mResult := cTexts[TBatchText.NotSplittable].Text;
      else
        mResult := cTexts[TBatchText.Failed].Fmt([mStep.Message]);
      end;
      mGroups := '';
      if mStep.Groups > 0 then
      begin
        mGroups := IntToStr(mStep.Groups);
      end;
      mLines.Add(Format('| %s | %d | %s | %s |', [mStep.Source.UnitName, mStep.Source.Lines, mGroups, mResult]));
    end;
    mLines.Add('');
    mLines.Add(cTexts[TBatchText.Totals].Fmt([mCounts[TUnitSplitBatchState.Applied],
      mCounts[TUnitSplitBatchState.Failed], mCounts[TUnitSplitBatchState.NotSplittable],
      mCounts[TUnitSplitBatchState.Planned]]));
    if ARest > 0 then
    begin
      mLines.Add(cTexts[TBatchText.Rest].Fmt([ARest]));
    end;
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Architecture.UnitSplit.Batch', cTexts);

end.
