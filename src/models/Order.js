import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  name: String,
  phone: String,
  address: String,
  product: { type: mongoose.Schema.Types.ObjectId, ref:'Product' }
},{timestamps:true});
export default mongoose.model('Order', schema);
