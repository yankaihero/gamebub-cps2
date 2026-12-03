import chisel3._
import net.gamebub.framework.Core
import net.gamebub.framework.interface._

class CpsCore extends Module with Core {
  // CPS1 / CPS1.5 / CPS2 native refresh rate: 59.6374 Hz
  val cpsFramePeriod = 1.0 / 59.6374
  val (displayClockMin, _) = ClocksV0.getClockDisplayHz(cpsFramePeriod)

  val io = IO(new Bundle {
    val clocks = new ClocksV0(
      clockSystemHz = 48_000_000,
      clockDisplayHz = displayClockMin,
      clockSpiHz = 192_000_000
    )
    val video = new VideoV0(
      videoWidth = 384,
      videoHeight = 224,
      colorDepthR = 4,
      colorDepthG = 4,
      colorDepthB = 4,
      framePeriod = cpsFramePeriod
    )
    val host  = new HostV0()
    val audio = new AudioV0()
    val input = new InputBasicV0()
    val sdram = new SdramV0(chips = 2)
    val sram  = new SramV0()
  })

  bindExtModule("cps_gamebub_top", io)
}
