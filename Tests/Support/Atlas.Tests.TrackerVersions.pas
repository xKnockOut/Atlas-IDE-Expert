/// <summary>Versionen aus dem Tracker für Tests: eine Quelle, die sich ihre Aufrufe merkt, und fertige
/// Zeilen.</summary>
unit Atlas.Tests.TrackerVersions;

interface

uses
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

type
  /// <summary>Quelle der Versionen für die Tests; merkt sich die Wünsche der Ansicht als Text.</summary>
  TFakeTrackerVersions = class(TInterfacedObject, IAtlasTrackerVersionsSource)
  private
    FView: TAtlasTrackerVersionsView;
    FCalls: TArray<string>;
    FMenuPoint: TPoint;
    /// <summary>Hängt AText an die gemerkten Aufrufe an.</summary>
    procedure Note(const AText: string);
  public
    /// <summary>Gezeigter Stand.</summary>
    function View: TAtlasTrackerVersionsView;
    /// <summary>Merkt „shown“.</summary>
    procedure Shown;
    /// <summary>Merkt „open Id“.</summary>
    procedure ShowOpen(const AId: string);
    /// <summary>Merkt „menu Id“ und die Stelle.</summary>
    procedure ShowMenu(const AId: string; const APoint: TPoint);
    /// <summary>Merkt „release Id“.</summary>
    procedure Release(const AId: string);
    /// <summary>Merkt „move Id“.</summary>
    procedure MoveOpen(const AId: string);
    /// <summary>Merkt „cancel“.</summary>
    procedure CancelMove;
    /// <summary>Merkt „browse“.</summary>
    procedure Browse;
    /// <summary>Merkt „assign“.</summary>
    procedure AssignProject;
    /// <summary>Gemerkte Aufrufe, durch Komma getrennt; danach ist die Liste leer. Führt vorher aus, was für die
    /// Nachrichtenschleife ansteht.</summary>
    function TakeCalls: string;
    /// <summary>Stand, den View liefert.</summary>
    property Shows: TAtlasTrackerVersionsView read FView write FView;
    /// <summary>Stelle des letzten Menüs.</summary>
    property MenuPoint: TPoint read FMenuPoint;
  end;

  /// <summary>Baut Zeilen und Stände.</summary>
  TTestVersions = class
  public
    /// <summary>Version AName (Id „id-AName“) mit Zahlen, ohne Datum, beide Befehle frei.</summary>
    class function Row(const AName: string; AOpen, ADone, ABlocked: Integer): TAtlasTrackerVersionRow; static;
    /// <summary>Geladener Stand mit den Zeilen ARows.</summary>
    class function Ready(const ARows: TArray<TAtlasTrackerVersionRow>): TAtlasTrackerVersionsView; static;
    /// <summary>Geladener Stand mit ACount Versionen „v1“, „v2“ …</summary>
    class function Many(ACount: Integer): TAtlasTrackerVersionsView; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

{ TFakeTrackerVersions }

procedure TFakeTrackerVersions.Note(const AText: string);
begin
  FCalls := FCalls + [AText];
end;

function TFakeTrackerVersions.View: TAtlasTrackerVersionsView;
begin
  Result := FView;
end;

procedure TFakeTrackerVersions.Shown;
begin
  Note('shown');
end;

procedure TFakeTrackerVersions.ShowOpen(const AId: string);
begin
  Note('open ' + AId);
end;

procedure TFakeTrackerVersions.ShowMenu(const AId: string; const APoint: TPoint);
begin
  FMenuPoint := APoint;
  Note('menu ' + AId);
end;

procedure TFakeTrackerVersions.Release(const AId: string);
begin
  Note('release ' + AId);
end;

procedure TFakeTrackerVersions.MoveOpen(const AId: string);
begin
  Note('move ' + AId);
end;

procedure TFakeTrackerVersions.CancelMove;
begin
  Note('cancel');
end;

procedure TFakeTrackerVersions.Browse;
begin
  Note('browse');
end;

procedure TFakeTrackerVersions.AssignProject;
begin
  Note('assign');
end;

function TFakeTrackerVersions.TakeCalls: string;
begin
  CheckSynchronize;
  Result := string.Join(',', FCalls);
  FCalls := nil;
end;

{ TTestVersions }

class function TTestVersions.Row(const AName: string; AOpen, ADone, ABlocked: Integer): TAtlasTrackerVersionRow;
begin
  Result := Default(TAtlasTrackerVersionRow);
  Result.Id := 'id-' + AName;
  Result.Name := AName;
  Result.Counts.Open := AOpen;
  Result.Counts.Done := ADone;
  Result.Counts.Blocked := ABlocked;
  Result.ReleaseText := AName + ' als veröffentlicht markieren …';
  if AOpen > 0 then
  begin
    Result.MoveText := IntToStr(AOpen) + ' offene Issues verschieben …';
  end;
end;

class function TTestVersions.Ready(const ARows: TArray<TAtlasTrackerVersionRow>): TAtlasTrackerVersionsView;
begin
  Result := Default(TAtlasTrackerVersionsView);
  Result.Status := TAtlasTrackerVersionsStatus.Ready;
  Result.Rows := ARows;
end;

class function TTestVersions.Many(ACount: Integer): TAtlasTrackerVersionsView;
var
  mRows: TArray<TAtlasTrackerVersionRow>;
  mIndex: Integer;
begin
  mRows := nil;
  SetLength(mRows, ACount);
  for mIndex := 0 to High(mRows) do
  begin
    mRows[mIndex] := Row('v' + IntToStr(mIndex + 1), mIndex + 1, 10, 0);
  end;
  Result := Ready(mRows);
end;

end.
