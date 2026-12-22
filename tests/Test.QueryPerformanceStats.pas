unit Test.QueryPerformanceStats;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  Domain.QueryResult;

type
  TTestQueryPerformanceStats = class(TTestCase)
  published
    procedure TestFormatIBExpertReportEmptyWhenNoData;
    procedure TestFormatIBExpertReportWithDmlAndCounters;
    procedure TestAssignFromAndClearCopyMemoryBuffers;
  end;

implementation

procedure TTestQueryPerformanceStats.TestFormatIBExpertReportEmptyWhenNoData;
var
  Perf: TQueryPerformanceStats;
begin
  Perf := TQueryPerformanceStats.Create;
  try
    AssertEquals('', Perf.FormatIBExpertReport);
  finally
    Perf.Free;
  end;
end;

procedure TTestQueryPerformanceStats.TestFormatIBExpertReportWithDmlAndCounters;
var
  Perf: TQueryPerformanceStats;
  Stat: TTablePerformanceStat;
  Report: string;
  OldSep: Char;
begin
  OldSep := FormatSettings.ThousandSeparator;
  FormatSettings.ThousandSeparator := '.';
  Perf := TQueryPerformanceStats.Create;
  try
    Perf.HasData := True;
    Perf.PrepareTimeMs := 0;
    Perf.ExecuteTimeMs := 782;
    Perf.CurrentMemoryBytes := 14170120;
    Perf.MaxMemoryBytes := 19289392;
    Perf.MemoryBuffers := 2048;
    Perf.DiskReads := 92645;
    Perf.DiskWrites := 124;
    Perf.MemoryFetches := 1559487;

    FillChar(Stat, SizeOf(Stat), 0);
    Stat.RelationId := 128;
    Stat.TableName := 'FERIAS_CONTROLE';
    Stat.Updates := 383;
    Stat.Inserts := 39;
    Perf.AddTableStat(Stat);

    Report := Perf.FormatIBExpertReport;
    AssertTrue(Pos('383 record(s) was(were) updated in FERIAS_CONTROLE', Report) > 0);
    AssertTrue(Pos('39 record(s) was(were) inserted into FERIAS_CONTROLE', Report) > 0);
    AssertTrue(Pos('------ Performance info ------', Report) > 0);
    AssertTrue(Pos('Prepare time = 0ms', Report) > 0);
    AssertTrue(Pos('Execute time = 782ms', Report) > 0);
    AssertTrue(Pos('Current memory = 14.170.120', Report) > 0);
    AssertTrue(Pos('Max memory = 19.289.392', Report) > 0);
    AssertTrue(Pos('Memory buffers = 2.048', Report) > 0);
    AssertTrue(Pos('Reads from disk to cache = 92.645', Report) > 0);
    AssertTrue(Pos('Writes from cache to disk = 124', Report) > 0);
    AssertTrue(Pos('Fetches from cache = 1.559.487', Report) > 0);
  finally
    Perf.Free;
    FormatSettings.ThousandSeparator := OldSep;
  end;
end;

procedure TTestQueryPerformanceStats.TestAssignFromAndClearCopyMemoryBuffers;
var
  Src, Dst: TQueryPerformanceStats;
begin
  Src := TQueryPerformanceStats.Create;
  Dst := TQueryPerformanceStats.Create;
  try
    Src.HasData := True;
    Src.MemoryBuffers := 4096;
    Dst.AssignFrom(Src);
    AssertEquals(4096, Dst.MemoryBuffers);
    Dst.Clear;
    AssertEquals(0, Dst.MemoryBuffers);
    AssertFalse(Dst.HasData);
  finally
    Src.Free;
    Dst.Free;
  end;
end;

initialization
  RegisterTest(TTestQueryPerformanceStats);

end.
