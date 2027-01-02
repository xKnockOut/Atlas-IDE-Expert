/// <summary>Aufträge der Willkommensseite, die auf den Leerlauf der IDE warten.</summary>
/// <remarks>
/// Je Name wartet höchstens ein Auftrag (#4720). Ohne VCL: Wann Leerlauf ist, sagt die Shell.</remarks>
unit Atlas.IDE.Welcome.Core.IdleQueue;

interface

uses
  System.SysUtils;

type
  /// <summary>Wartende Aufträge in der Reihenfolge ihres Eintreffens; nur im Hauptthread.</summary>
  TAtlasWelcomeIdleQueue = class
  private type
    /// <summary>Ein wartender Auftrag.</summary>
    TItem = record
      Name: string;
      Work: TProc;
    end;
  private
    FItems: TArray<TItem>;
    /// <summary>Platz des Auftrags AName; -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
  public
    /// <summary>AWork unter AName einreihen; wartet dort schon ein Auftrag, ersetzt AWork ihn an seinem Platz.
    /// </summary>
    procedure Put(const AName: string; const AWork: TProc);
    /// <summary>Leerlauf: führt aus, was jetzt wartet. Was dabei neu dazukommt, wartet auf den nächsten; wirft ein
    /// Auftrag, bleiben die übrigen stehen.</summary>
    procedure Idle;
    /// <summary>Verwirft alle wartenden Aufträge.</summary>
    procedure Clear;
  end;

implementation

{ TAtlasWelcomeIdleQueue }

function TAtlasWelcomeIdleQueue.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FItems) do
  begin
    if FItems[mIndex].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasWelcomeIdleQueue.Put(const AName: string; const AWork: TProc);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AName);
  if mIndex < 0 then
  begin
    mIndex := Length(FItems);
    SetLength(FItems, mIndex + 1);
    FItems[mIndex].Name := AName;
  end;
  FItems[mIndex].Work := AWork;
end;

procedure TAtlasWelcomeIdleQueue.Idle;
var
  mLeft: Integer;
  mWork: TProc;
begin
  mLeft := Length(FItems);
  // Ein Auftrag kann Nachrichten verarbeiten und dabei den nächsten Leerlauf auslösen: Länge jedes Mal prüfen.
  while (mLeft > 0) and (Length(FItems) > 0) do
  begin
    Dec(mLeft);
    mWork := FItems[0].Work;
    Delete(FItems, 0, 1);
    mWork();
  end;
end;

procedure TAtlasWelcomeIdleQueue.Clear;
begin
  FItems := nil;
end;

end.
